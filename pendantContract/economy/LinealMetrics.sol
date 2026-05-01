// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title MetricsAdapter
 * @notice Almacena los resultados de los cálculos LCL (alpha) e IDP 
 * realizados por los backends (Liquidity Monitor y Performance Oracle).
 */
contract LinealMetrics is AccessControl {
    
    // Rol para la entidad que publica los resultados finales de las métricas
    bytes32 public constant METRICS_UPDATER_ROLE = keccak256("METRICS_UPDATER_ROLE");

    // Alpha (LCL) y IDP (ambos como enteros, ej: 95 para 0.95, 66 para 0.66)
    uint256 public currentAlpha; 
    uint256 public currentIDP;
    
    event MetricsUpdated(uint256 indexed newAlpha, uint256 indexed newIDP);

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }
    
    function updateMetrics(uint256 _newAlpha, uint256 _newIDP) public onlyRole(METRICS_UPDATER_ROLE) {
        // Validación: Alpha y IDP no pueden ser mayores a 100 (1.0x) para evitar errores de cálculo en UnlockManager
        require(_newAlpha <= 120 && _newIDP <= 100, "Invalid metric value");
        
        currentAlpha = _newAlpha;
        currentIDP = _newIDP;
        emit MetricsUpdated(_newAlpha, _newIDP);
    }
    
    function getMetrics() public view returns (uint256 alpha, uint256 idp) {
        return (currentAlpha, currentIDP);
    }
}