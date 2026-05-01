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
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier,
        address _nativeTokenAddress,
        address _incomeTokenAddress,
        address _treasuryAddress,
        address _rewardsPoolAddress,
        address _dexRouterAddress, 
        address _lpPoolAddress
    ) external returns (address) {
        
        LinealPayMaster newPayMaster = new LinealPayMaster(
            _signers,
            _required,
            _guardian,
            _zkVerifier,
            _nativeTokenAddress,
            _incomeTokenAddress,
            _treasuryAddress,
            _rewardsPoolAddress,
            _dexRouterAddress,
            _lpPoolAddress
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
