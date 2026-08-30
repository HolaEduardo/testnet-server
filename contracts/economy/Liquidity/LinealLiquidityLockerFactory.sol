// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "contracts/economy/Liquidity/LinealLiquidityLocker.sol";
/**
 * @title LinealLiquidityLockerFactory
 * @notice Fábrica para desplegar múltiples motores de liquidez/inflación.
 * Permite que cada corporación o facción asigne sus propios tokens, métricas y 
 * su propia junta de guardianes (firmadores).
 */
contract LinealLiquidityLockerFactory {
    
    address[] public deployedLockers;

    event LockerCreated(address indexed lockerAddress, address indexed tokenAddress, address creator);

    function createLocker(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address _tokenAddress, 
        address _metricsAdapterAddress,
        uint256 _initialVestingSupply, 
        uint256 _maxUnlockPerPeriod 
    ) external returns (address) {
        
        LinealLiquidityLocker newLocker = new LinealLiquidityLocker(
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum,
            _tokenAddress,
            _metricsAdapterAddress,
            _initialVestingSupply,
            _maxUnlockPerPeriod
        );
        
        address lockerAddress = address(newLocker);
        deployedLockers.push(lockerAddress);

        emit LockerCreated(lockerAddress, _tokenAddress, msg.sender);
        
        return lockerAddress;
    }

    function getDeployedLockers() external view returns (address[] memory) {
        return deployedLockers;
    }
}
