// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/utils/Pausable.sol";
import "../../governance/LinealQorum.sol";
import "../../economy/Interfaces/IDEXRouter.sol";
import "../../economy/Interfaces/IQorumsToken.sol";
import "../../economy/Interfaces/IIncomeToken.sol";

/**
 * @title PaymentRouter
 * @notice Splitter de ingresos genérico y estándar (no ligado a roles fijos).
 * El multisig define post-despliegue N destinatarios, cada uno con:
 *   - un porcentaje (basis points, base 10000)
 *   - un tipo de acción: TRANSFER (transferencia directa) o BUYBACK_BURN (swap + burn)
 * Este contrato debe tener el BURNER_ROLE en QorumsToken.
 */
contract LinealPayMaster is LinealQorum, Pausable {

    IQorumsToken public immutable QORUMS;
    IIncomeToken public immutable INCOME_TOKEN; // Ej. USDC
    IDEXRouter public immutable DEX_ROUTER;

    address public feeSplitter; // Contrato autorizado para enviar fondos
    address public immutable lpPoolAddress; // Reservado: no forma parte del split actual

    uint256 public constant BPS_DENOMINATOR = 10000;
    uint256 public constant MAX_RECIPIENTS = 20; // límite de seguridad para evitar gas-DoS en el loop

    enum DistType {
        TRANSFER,      // envía incomeAmount * bps a `account`
        BUYBACK_BURN   // compra QORUMS en el DEX con incomeAmount * bps y lo quema
    }

    struct Recipient {
        address account; // ignorado cuando distType == BUYBACK_BURN
        uint256 bps;
        DistType distType;
        string label;    // etiqueta legible, informativa (ej. "Founder", "Rewards Pool", "Protocol Burn")
    }

    // Tokenomics vigente, 100% configurable por el multisig vía setDistribution()
    Recipient[] public recipients;

    event RevenueDistributed(uint256 incomeAmount, uint256 recipientsCount);
    event RecipientPaid(uint256 indexed index, address indexed account, DistType distType, uint256 amount);
    event BuybackAndBurn(uint256 incomeSpent, uint256 qorumsBurned);
    event DistributionUpdated(uint256 recipientsCount);

    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address _qorumsTokenAddress,
        address _incomeTokenAddress,
        address _dexRouterAddress
    ) LinealQorum(_machines, _requiredMachines, _institutions, _requiredInstitutions, _humans, _requiredHumans, _recoveryQuorum) {

        QORUMS = IQorumsToken(_qorumsTokenAddress);
        INCOME_TOKEN = IIncomeToken(_incomeTokenAddress);
        DEX_ROUTER = IDEXRouter(_dexRouterAddress);
        lpPoolAddress = _dexRouterAddress;
    }

    // --- SEGURIDAD Y ADMINISTRACIÓN MULTISIG ---

    function setFeeSplitter(address _feeSplitter) public onlyServers {
        bytes32 txHash = keccak256(abi.encodePacked("setFeeSplitter", _feeSplitter, actionNonce["setFeeSplitter"]));
        if (confirmServers(txHash, "setFeeSplitter")) {
            feeSplitter = _feeSplitter;
        }
    }

    /**
     * @notice Redefine por completo el tokenomics de distribución. Estándar y genérico:
     * el multisig puede definir cualquier número de destinatarios (hasta MAX_RECIPIENTS),
     * cada uno con su propio porcentaje y tipo de acción.
     * @dev Los `bps` deben sumar exactamente 10000. Para entradas TRANSFER, `accounts[i]`
     * es la dirección destino. Para BUYBACK_BURN, `accounts[i]` se ignora (pasar address(0)).
     * Requiere confirmServeración multisig, igual que el resto de funciones administrativas.
     */
    function setDistribution(
        address[] calldata accounts,
        uint256[] calldata bpsValues,
        DistType[] calldata distTypes,
        string[] calldata labels
    ) public onlyServers {
        uint256 len = accounts.length;
        require(len > 0 && len <= MAX_RECIPIENTS, "PayMaster: invalid recipients length");
        require(
            bpsValues.length == len && distTypes.length == len && labels.length == len,
            "PayMaster: array length mismatch"
        );

        uint256 totalBps;
        for (uint256 i = 0; i < len; i++) {
            if (distTypes[i] == DistType.TRANSFER) {
                require(accounts[i] != address(0), "PayMaster: invalid recipient address");
            }
            totalBps += bpsValues[i];
        }
        require(totalBps == BPS_DENOMINATOR, "PayMaster: bps must sum to 10000");

        bytes32 txHash = keccak256(
            abi.encodePacked(
                "setDistribution",
                keccak256(abi.encode(accounts, bpsValues, distTypes)),
                actionNonce["setDistribution"]
            )
        );
        if (confirmServers(txHash, "setDistribution")) {
            delete recipients;
            for (uint256 i = 0; i < len; i++) {
                recipients.push(Recipient(accounts[i], bpsValues[i], distTypes[i], labels[i]));
            }
            emit DistributionUpdated(len);
        }
    }

    function pause() public onlyServers {
        bytes32 txHash = keccak256(abi.encodePacked("pause", actionNonce["pause"]));
        if (confirmServers(txHash, "pause")) {
            _pause();
        }
    }

    function unpause() public onlyServers {
        bytes32 txHash = keccak256(abi.encodePacked("unpause", actionNonce["unpause"]));
        if (confirmServers(txHash, "unpause")) {
            _unpause();
        }
    }

    /**
     * @notice Permite a los guardianes aprobar al DEXRouter para gastar INCOME_TOKEN
     * @dev Necesario para que _executeBuybackAndBurn pueda hacer swaps
     */
    function approveDEXRouter(uint256 amount) public onlyServers {
        bytes32 txHash = keccak256(abi.encodePacked("approveDEXRouter", amount, actionNonce["approveDEXRouter"]));
        if (confirmServers(txHash, "approveDEXRouter")) {
            INCOME_TOKEN.approve(address(DEX_ROUTER), amount);
        }
    }

    // --- LECTURA DE TOKENOMICS ---

    function getRecipientsCount() external view returns (uint256) {
        return recipients.length;
    }

    function getAllRecipients() external view returns (Recipient[] memory) {
        return recipients;
    }

    // --- LÓGICA CENTRAL DE DISTRIBUCIÓN ---

    /**
     * @notice Recibe una cantidad de tokens de ingreso y la reparte según el array
     * `recipients` vigente, 100% definido por el multisig vía setDistribution().
     * @dev Asume que los tokens de ingreso ya han sido transferidos al PaymentRouter,
     * usualmente desde el FeeSplitter o directamente por el Admin.
     */
    function distributeRevenue(uint256 incomeAmount) public whenNotPaused {
        require(msg.sender == feeSplitter, "PaymentRouter: Only authorized FeeSplitter");
        require(INCOME_TOKEN.balanceOf(address(this)) >= incomeAmount, "Insufficient income balance");

        uint256 len = recipients.length;
        for (uint256 i = 0; i < len; i++) {
            Recipient memory r = recipients[i];
            uint256 amount = (incomeAmount * r.bps) / BPS_DENOMINATOR;
            if (amount == 0) continue;

            if (r.distType == DistType.BUYBACK_BURN) {
                _executeBuybackAndBurn(amount);
            } else {
                INCOME_TOKEN.transfer(r.account, amount);
            }
            emit RecipientPaid(i, r.account, r.distType, amount);
        }

        emit RevenueDistributed(incomeAmount, len);
    }

    // --- FUNCIONES INTERNAS ---

    /**
     * @dev Compra tokens QORUMS y los quema (Buyback & Burn).
     */
    function _executeBuybackAndBurn(uint256 incomeAmount) internal {
        address[] memory path = new address[](2);
        path[0] = address(INCOME_TOKEN);
        path[1] = address(QORUMS);

        uint256[] memory amounts = DEX_ROUTER.swapExactTokensForTokens(
            incomeAmount,
            1, // amountOutMin (tolerancia de deslizamiento baja para MVP — revisar antes de producción)
            path,
            address(this),
            block.timestamp
        );

        uint256 qorumsToReturn = amounts[amounts.length - 1];

        if (qorumsToReturn > 0) {
            QORUMS.returnToReserve(qorumsToReturn);
            emit BuybackAndBurn(incomeAmount, qorumsToReturn);
        }
    }

    receive() external payable {}
}
