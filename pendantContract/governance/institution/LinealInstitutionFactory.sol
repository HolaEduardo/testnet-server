// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./LinealInstitution.sol";
import "../bank/LinealQorumBank.sol";

/**
 * @title LinealInstitutionFactory
 * @notice Fábrica maestra para inicializar nuevas Instituciones en el juego/ecosistema.
 * Almacena el registro global de corporaciones.
 */
contract LinealInstitutionFactory {
    
    address[] public deployedInstitutions;

    event InstitutionCreated(
        address indexed institutionAddress, 
        string name, 
        address creator
    );

    /**
     * @notice Crea una Institución desde cero.
     * El banco se desplegará posteriormente y se ligará a esta entidad.
     */
    function createInstitution(
        string memory _name,
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier
    ) external returns (address) {
        
        // Desplegar el Smart Contract de la Institución
        LinealInstitution newInstitution = new LinealInstitution(
            _name,
            _signers,
            _required,
            _guardian,
            _zkVerifier
        );

        address institutionAddress = address(newInstitution);
        deployedInstitutions.push(institutionAddress);

        emit InstitutionCreated(institutionAddress, _name, msg.sender);

        return institutionAddress;
    }

    /**
     * @notice Devuelve todas las instituciones registradas
     */
    function getDeployedInstitutions() external view returns (address[] memory) {
        return deployedInstitutions;
    }
}
