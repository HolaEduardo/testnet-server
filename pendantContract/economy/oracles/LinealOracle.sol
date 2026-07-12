// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title PriceOracleAdapter
 * @notice Arbitro de Precios Seguro. Almacena el Precio TWAP (Time-Weighted Average Price) 
 * consumido por el backend desde fuentes descentralizadas (Chainlink/Pyth).
 */
contract LinealOracle is AccessControl {
    
    // Rol para la entidad (script de Liquidity Monitor Backend) que alimenta el precio
    bytes32 public constant PRICE_UPDATER_ROLE = keccak256("PRICE_UPDATER_ROLE");

    // Precio del token (usando 10^8 de precisión para simular oráculos comunes)
    uint256 public currentPriceTWAP; 
    uint256 public lastPriceUpdate; 

    event PriceUpdated(uint256 indexed newPrice, address indexed updater);
    
    constructor() {
        // El deployer es el administrador
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    /**
     * @notice Permite al PRICE_UPDATER_ROLE actualizar el precio TWAP seguro.
     * @param _newPrice El nuevo valor del precio con la precisión adecuada (ej: 10^8).
     */
    function updatePrice(uint256 _newPrice) public onlyRole(PRICE_UPDATER_ROLE) {
        currentPriceTWAP = _newPrice;
        lastPriceUpdate = block.timestamp;
        emit PriceUpdated(_newPrice, msg.sender);
    }
    
    function getPrice() public view returns (uint256 price) {
        return currentPriceTWAP;
    }
}