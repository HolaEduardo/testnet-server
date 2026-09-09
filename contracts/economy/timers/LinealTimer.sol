// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "../../governance/LinealQorum.sol";
/**
 * @title LPTimelock
 * @notice Contrato para bloquear el 50% de los tokens destinados a Liquidity & MM.
 * El bloqueo es por 6 meses (180 días) y sólo el propietario (Guardian Multisig) puede liberar los tokens.
 */
contract LinealTimer is LinealQorum {
    
    IERC20 public immutable token;

    // Cantidad total de tokens bloqueados
    uint256 public immutable totalLockedAmount;
    
    // Tiempo de desbloqueo (6 meses después del despliegue/TGE)
    uint256 public immutable unlockTime; 
    
    // La entidad que recibirá los tokens desbloqueados (ej: la wallet de Liquidity MM)
    address public immutable receiverAddress;

    event TokensReleased(uint256 amount);
    
    // Constantes de tiempo (en segundos)
    uint256 private constant SIX_MONTHS_IN_SECONDS = 180 days; // 180 días equivalen a ~6 meses

    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address _tokenAddress,
        uint256 _totalLockedAmount,
        address _receiverAddress
    )         LinealQorum(
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum
    ) {
        require(_tokenAddress != address(0), "LPTimelock: Invalid token address");
        require(_totalLockedAmount > 0, "LPTimelock: Amount must be > 0");
        require(_receiverAddress != address(0), "LPTimelock: Invalid receiver");

        token = IERC20(_tokenAddress);
        totalLockedAmount = _totalLockedAmount;
        receiverAddress = _receiverAddress;
        
        // El tiempo de bloqueo es de 6 meses (180 días) a partir del momento de despliegue.
        unlockTime = block.timestamp + SIX_MONTHS_IN_SECONDS;
    }

    /**
     * @notice Libera los tokens bloqueados al receiverAddress una vez que el tiempo de bloqueo ha expirado.
     * @dev Solo puede ser llamada por el propietario (DAO/Multisig) después del unlockTime.
     */
    function release() public onlyServers {
        require(block.timestamp >= unlockTime, "LPTimelock: Not yet unlocked");

        bytes32 txHash = keccak256(abi.encodePacked("release", actionNonce["release"]));

        if (confirmServers(txHash, "release")) {
            // Obtenemos el balance actual del contrato, que debe ser la cantidad bloqueada.
            uint256 amountToRelease = token.balanceOf(address(this));
            
            // Verificación de que no se hayan retirado tokens accidentalmente.
            require(amountToRelease == totalLockedAmount, "LPTimelock: Balance mismatch");
            require(amountToRelease > 0, "LPTimelock: No tokens to release");

            // Transfiere todos los tokens al receptor designado
            bool success = token.transfer(receiverAddress, amountToRelease);
            require(success, "LPTimelock: Token transfer failed");

            emit TokensReleased(amountToRelease);
        }
    }
}