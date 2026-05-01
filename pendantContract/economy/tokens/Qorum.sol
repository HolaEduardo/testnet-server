// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { ERC20Permit } from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import "../../governance/LinealQorum.sol";

/**
 * @title Qorum
 * @author Diggitaly Research
 */
contract Qorum is ERC20, ERC20Permit, LinealQorum {

    // Suministro Total: 1,000,000,000 * 1e18 (FIJO en constructor)
    uint256 public constant TOTAL_SUPPLY = 1_000_000_000 * 1e18;

    // Wallet de reserva (guarda tokens fuera de circulación)
    address public immutable reserve;

    event TokensReleased(address indexed from, address indexed to, uint256 amount);
    event TokensReturned(address indexed from, uint256 amount);

    /**
     * @notice Constructor - mintea todo el supply a la reserva.
     * @param name Nombre del token
     * @param symbol Símbolo del token
     * @param _reserve La dirección que actuará como reserva y dueño (ej. el Banco)
     */
    constructor(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier,
        string memory name, 
        string memory symbol, 
        address _reserve
    ) ERC20(name, symbol) ERC20Permit(name) LinealQorum(_signers, _required, _guardian, _zkVerifier) {
        require(_reserve != address(0), "Qorum: reserve is zero address");
        reserve = _reserve;
        _mint(reserve, TOTAL_SUPPLY);
    }

    /**
     * @notice Libera tokens desde la reserva hacia un destinatario.
     * @dev Solo el owner (equipo) puede liberar tokens a circulación.
     * @param to Destinatario de los tokens.
     * @param amount Cantidad de tokens a liberar.
     */
    function releaseFromReserve(address to, uint256 amount) external onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked(
            "releaseFromReserve",
            to,
            amount,
            actionNonce["releaseFromReserve"]
        ));

        if (_confirmAction(txHash, "releaseFromReserve")) {
            require(to != address(0), "Quorum: invalid recipient");
            require(amount > 0, "Quorum: amount = 0");
            require(balanceOf(reserve) >= amount, "Quorum: insufficient reserve");

            // Transferir desde la reserva al destinatario
            _transfer(reserve, to, amount);
            emit TokensReleased(reserve, to, amount);
        }
    }

    /**
     * @notice Retorna tokens a la reserva (simula "burn" retirando de circulación).
     * @dev El caller debe tener los tokens y aprobar previamente.
     * @param amount Cantidad de tokens a retornar a la reserva.
     */
    function returnToReserve(uint256 amount) external {
        require(amount > 0, "Quorum: amount = 0");
        require(balanceOf(msg.sender) >= amount, "Quorum: insufficient balance");

        // Transferir del caller a la reserva
        _transfer(msg.sender, reserve, amount);
        emit TokensReturned(msg.sender, amount);
    }

    /**
     * @notice Devuelve la cantidad de tokens en la reserva (fuera de circulación).
     * @return Balance de la wallet de reserva.
     */
    function getReserveBalance() external view returns (uint256) {
        return balanceOf(reserve);
    }

    /**
     * @notice Devuelve la cantidad de tokens en circulación.
     * @return Total supply menos balance de reserva.
     */
    function getCirculatingSupply() external view returns (uint256) {
        return TOTAL_SUPPLY - balanceOf(reserve);
    }
}
