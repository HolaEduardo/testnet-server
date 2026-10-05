// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {LinealCitizens} from "../identity/LinealCitizens.sol";
import {LinealToken} from "../economy/token/LinealToken.sol";
import {LinealInstitution} from "../institution/LinealInstitution.sol";
import {LinealQorumBank} from "../economy/banks/LinealQorumBank.sol";

contract LinealGenesis {

    address public institutionAddress;
    address public bankAddress;
    address public identityAdress;

    constructor(
        string memory _institutionName,
        string memory _institutionDescription,
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredMachines,
        uint256 _requiredInstitutions,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    )  {

        LinealInstitution institution = new LinealInstitution(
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

        LinealCitizens identity = new LinealCitizens(
            "Lineal Citizen's",
            "LC",
            _machines,
            _institutions,
            _humans,
            _requiredMachines,
            _requiredInstitutions,
            _requiredHumans,
            _recoveryQuorum
        );

        LinealQorumBank bank = new LinealQorumBank(
            address(institution)
        );

        institution.setLinealContracts(address(identity), address(bank));

        institutionAddress = address(institution);
        bankAddress = address(bank);
        identityAdress = address(identity);
    }

    /**
     * @notice Devuelve la dirección de la Institución creada en el Genesis.
     */
    function getInstitutionAddress() external view returns (address) {
        return institutionAddress;
    }

    /**
     * @notice Devuelve la dirección del Banco vinculado a la Institución.
     */
    function getBankAddress() external view returns (address) {
        return bankAddress;
    }

    /**
     * @notice Devuelve la dirección del contrato de Identidad (LinealCitizens).
     */
    function getIdentityAddress() external view returns (address) {
        return identityAdress;
    }

    /**
     * @notice Devuelve las cuatro direcciones del despliegue en un solo llamado.
     */
    function getAllAddresses() external view returns (
        address _institution,
        address _bank,
        address _identity
    ) {
        return (institutionAddress, bankAddress, identityAdress);
    }
}