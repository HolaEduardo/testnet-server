// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {LinealQorum} from "../governance/LinealQorum.sol";
import {LinealCitizens} from "../identity/LinealCitizens.sol";
import {LinealToken} from "../economy/token/LinealToken.sol";
import {LinealInstitution} from "../institution/LinealInstitution.sol";

contract LinealGenesis is LinealQorum {

    event Deployed(address addr);

    constructor(
        string memory _institutionName,
        string memory _coinName,
        string memory _coinSymbol,
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address _stableCoinAddress
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum
    )  {

        LinealCitizens identity = new LinealCitizens();

        LinealInstitution institution = new LinealInstitution(
        _institutionName,
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum,
            _stableCoinAddress
        );

        LinealQorumBank bank = new LinealQorumBank(
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum,
            address(institution)
        );

        LinealToken token = new LinealToken(
            _coinName,
            _coinSymbol,
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum
        );

        institution.setLinealContracts()(address(identity), address(token), address(bank), address(_stableCoinAddress);


    }

}