// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title VestingEscrow
 * @notice Contrato genérico para manejar el Vesting (Cliff + Lineal) de categorías estáticas
 * como Equipo, Inversores y Ecosystem.
 */
contract LinealCredits {

    IERC20 public immutable token;

    // Beneficiario del vesting (ej: Multisig del equipo o del inversor)
    address public immutable beneficiary;

    // Cantidad total a desbloquear
    uint256 public immutable totalAmount;

    // Tiempo de inicio (normalmente el TGE o el despliegue del contrato)
    uint256 public immutable startTime;

    // Duración del período Cliff (segundos, ej: 12 meses)
    uint256 public immutable cliffDuration;

    // Duración total del vesting (segundos, ej: 36 meses, incluye el Cliff)
    uint256 public immutable vestDuration;

    event TokensReleased(uint256 amount);
    event TokensRevoked();

    constructor(
        address _token,
        address _beneficiary,
        uint256 _totalAmount,
        uint256 _startTime,
        uint256 _cliffDuration,
        uint256 _vestDuration
    ) {
        require(_token != address(0), "Vesting: Invalid token address");
        require(_beneficiary != address(0), "Vesting: Invalid beneficiary");
        require(_vestDuration > 0, "Vesting: Vest duration must be > 0");
        require(_cliffDuration <= _vestDuration, "Vesting: Cliff must be <= vest duration");

        token = IERC20(_token);
        beneficiary = _beneficiary;
        totalAmount = _totalAmount;
        startTime = _startTime;
        cliffDuration = _cliffDuration;
        vestDuration = _vestDuration;
    }

    /**
     * @notice Devuelve la cantidad total de tokens que ya pueden ser retirados por el beneficiario.
     */
    function releasableAmount() public view returns (uint256) {
        uint256 released = token.balanceOf(beneficiary); 

        //  Uso de resta nativa (-)
        uint256 timeElapsed = block.timestamp - startTime; 

        // 1. PERÍODO CLIFF
        if (timeElapsed < cliffDuration) {
            return 0;
        }

        // 2. PERÍODO VESTING LINEAL
        uint256 vestedAmount;

        if (timeElapsed >= vestDuration) {
            vestedAmount = totalAmount;
        } else {
            //  Uso de operadores nativos (* y /)
            // Formula lineal: totalAmount * (timeElapsed / vestDuration)
            vestedAmount = (totalAmount * timeElapsed) / vestDuration;
        }

        // La cantidad a liberar es el monto vestido menos lo ya retirado
        if (vestedAmount > released) {
            //  Uso de resta nativa (-)
            return vestedAmount - released;
        } else {
            return 0;
        }
    }

    /**
     * @notice Permite al beneficiario retirar los tokens disponibles.
     */
    function release() public {
        require(msg.sender == beneficiary, "Vesting: Only beneficiary can release");
        
        uint256 amount = releasableAmount();
        require(amount > 0, "Vesting: No tokens due yet");

        bool success = token.transfer(beneficiary, amount);
        require(success, "Vesting: Token transfer failed");

        emit TokensReleased(amount);
    }
}