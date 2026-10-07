// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {LinealInstitution} from "../institution/LinealInstitution.sol";

contract LinealGenesis {

    struct Deployment {
        address institution;
        address bank;
        uint256 deployedAt;
    }

    Deployment[] private _deployments;

    event InstitutionDeployed(
        uint256 indexed id,
        address indexed institution,
        address bank
    );

    error EmptyName();

    function deploy(
        address _tokenAddress,
        uint256 _bps,
        string memory _institutionName,
        string memory _institutionDescription,
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredMachines,
        uint256 _requiredInstitutions,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    ) external returns (address institutionAddr, address bankAddr) {
        if (bytes(_institutionName).length == 0) revert EmptyName();

        LinealInstitution institution = new LinealInstitution(
            _tokenAddress,
            _bps,
            _institutionName,
            _institutionDescription,
            _machines,
            _institutions,
            _humans,
            _requiredMachines,
            _requiredInstitutions,
            _requiredHumans,
            _recoveryQuorum
        );

        institutionAddr = address(institution);
        bankAddr = institution.institutionBank();

        _deployments.push(Deployment({
            institution: institutionAddr,
            bank: bankAddr,
            deployedAt: block.timestamp
        }));

        emit InstitutionDeployed(_deployments.length - 1, institutionAddr, bankAddr);
    }

    /// @notice Lista paginada para no exceder el límite de gas/respuesta del RPC.
    function getDeployments(uint256 offset, uint256 limit) external view returns (Deployment[] memory page) {
        uint256 total = _deployments.length;
        if (offset >= total) return new Deployment[](0);
        uint256 end = offset + limit > total ? total : offset + limit;
        page = new Deployment[](end - offset);
        for (uint256 i = offset; i < end; i++) {
            page[i - offset] = _deployments[i];
        }
    }

    /// @notice Lista completa de instituciones desplegadas.
    function getInstitutions() external view returns (address[] memory list) {
        list = new address[](_deployments.length);
        for (uint256 i = 0; i < list.length; i++) {
            list[i] = _deployments[i].institution;
        }
    }
}