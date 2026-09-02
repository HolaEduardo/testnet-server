// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./LinealPayMaster.sol";

/**
 * @title LinealPayMasterFactory
 * @notice Fábrica para desplegar enrutadores de pago independientes.
 * Permite que cada corporación despliegue su propio PayMaster con su propia
 * moneda nativa, su token de ingreso (ej. USDC corporativo) y su propia junta de firmadores.
 */
contract LinealPayMasterFactory {
    
    address[] public deployedPayMasters;

    event PayMasterCreated(address indexed payMasterAddress, address indexed nativeToken, address indexed incomeToken, address creator);

    function createPayMaster(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address _nativeTokenAddress,
        address _incomeTokenAddress,
        address _dexRouterAddress
    ) external returns (address) {
        
        LinealPayMaster newPayMaster = new LinealPayMaster(
        _machines,
        _requiredMachines,
    _institutions,
         _requiredInstitutions,
    _humans,
         _requiredHumans,
         _recoveryQuorum,
            _nativeTokenAddress,
            _incomeTokenAddress,
            _dexRouterAddress
        );
        
        address payMasterAddress = address(newPayMaster);
        deployedPayMasters.push(payMasterAddress);

        emit PayMasterCreated(payMasterAddress, _nativeTokenAddress, _incomeTokenAddress, msg.sender);
        
        return payMasterAddress;
    }

    function getDeployedPayMasters() external view returns (address[] memory) {
        return deployedPayMasters;
    }
}
