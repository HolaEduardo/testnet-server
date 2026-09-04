// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "../../../contracts/governance/LinealQorum.sol";
/**
 * @title PriceOracleAdapter
 * @notice Arbitro de Precios Seguro. Almacena el Precio TWAP (Time-Weighted Average Price) 
 * consumido por el backend desde fuentes descentralizadas (Chainlink/Pyth).
 */
contract LinealOracle is LinealQorum {
    
    uint256 public currentPriceTWAP; 
    uint256 public lastPriceUpdate; 

    event PriceUpdated(uint256 indexed newPrice, address indexed updater);
    
    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    0,
    6
    ) {}
    /**
     * @notice Permite al PRICE_UPDATER_ROLE actualizar el precio TWAP seguro.
     * @param _newPrice El nuevo valor del precio con la precisión adecuada (ej: 10^8).
     */
    function updatePrice(uint256 _newPrice) public onlySigner {
        currentPriceTWAP = _newPrice;
        lastPriceUpdate = block.timestamp;
        emit PriceUpdated(_newPrice, msg.sender);
    }
    
    function getPrice() public onlySigner view returns (uint256 price) {
        return currentPriceTWAP;
    }
}