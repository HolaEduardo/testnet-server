// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./tokens/Qorum.sol";

/**
 * @title QorumFactory
 * @notice Fábrica para desplegar nuevos tokens bajo el estándar Qorum.
 * Permite que cada nueva moneda sea su propia entidad con un nombre y reserva definidos.
 */
contract QorumFactory {
    
    // Almacenamos el registro de tokens creados
    address[] public deployedTokens;

    event QorumCreated(
        address indexed tokenAddress, 
        string name, 
        string symbol, 
        address indexed reserve,
        address creator
    );

    /**
     * @notice Despliega un nuevo ecosistema de token Qorum (1B supply fijo).
     * @param _signers Array de guardianes MultiSig
     * @param _required Firmas requeridas
     * @param _guardian El Guardian de emergencia
     * @param _zkVerifier El verificador ZK
     * @param name Nombre de la moneda (ej. "POPCORNS")
     * @param symbol Símbolo de la moneda (ej. "POP")
     * @param reserve La wallet o contrato (ej. LinealQorumBank) que será el dueño inicial
     * @return Dirección del nuevo contrato Qorum desplegado
     */
    function createQorum(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier,
        string memory name,
        string memory symbol,
        address reserve
    ) external returns (address) {
        require(reserve != address(0), "QorumFactory: reserve cannot be zero");

        // Despliega un nuevo contrato Qorum con blindaje MultiSig
        Qorum newToken = new Qorum(
            _signers, 
            _required, 
            _guardian, 
            _zkVerifier, 
            name, 
            symbol, 
            reserve
        );
        
        address tokenAddress = address(newToken);
        deployedTokens.push(tokenAddress);

        emit QorumCreated(tokenAddress, name, symbol, reserve, msg.sender);
        
        return tokenAddress;
    }

    /**
     * @notice Devuelve todos los tokens desplegados por esta fábrica
     */
    function getDeployedTokens() external view returns (address[] memory) {
        return deployedTokens;
    }
}
