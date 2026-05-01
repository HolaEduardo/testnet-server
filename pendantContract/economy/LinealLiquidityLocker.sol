// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/utils/Pausable.sol";
import "../interfaces/IPopcornsToken.sol";
import "../interfaces/IMetricsAdapter.sol";
import "../governance/LinealQorum.sol";

/**
 * @title UnlockManager
 * @notice Maneja el vesting dinámico LCL/IDP para la categoría "Comunidad / Recompensas" (25%).
 * La acuñación solo ocurre si el alpha y el IDP son suficientes, leídos del MetricsAdapter.
 */
contract LinealLiquidityLocker is LinealQorum, Pausable {
    
    IPopcornsToken public immutable POPCORNS;
    IMetricsAdapter public immutable metricsAdapter;
    
    uint256 public remainingSupply; 
    uint256 public maxUnlockPerPeriod; // Máxima cantidad de tokens a desbloquear en un periodo

    event UnlockExecuted(uint256 amount, uint256 alpha, uint256 idp);
    
    constructor(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier,
        address _popcornsTokenAddress, 
        address _metricsAdapterAddress, // Contrato que provee alpha e IDP
        uint256 _initialVestingSupply, 
        uint256 _maxUnlockPerPeriod 
    ) LinealQorum(_signers, _required, _guardian, _zkVerifier) {
        POPCORNS = IPopcornsToken(_popcornsTokenAddress);
        metricsAdapter = IMetricsAdapter(_metricsAdapterAddress);
        remainingSupply = _initialVestingSupply;
        maxUnlockPerPeriod = _maxUnlockPerPeriod;
    }

    // --- FUNCIONES DE SEGURIDAD Y ADMINISTRACIÓN ---

    function pause() public onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked("pause", actionNonce["pause"]));
        if (_confirmAction(txHash, "pause")) {
            _pause();
        }
    }

    function unpause() public onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked("unpause", actionNonce["unpause"]));
        if (_confirmAction(txHash, "unpause")) {
            _unpause();
        }
    }

    // --- LÓGICA CENTRAL LCL/IDP (CALCULADORA) ---

    /**
     * @notice Implementa la lógica LCL/IDP del documento técnico.
     * @param _alpha Índice Alpha.
     * @param _idp Índice IDP.
     * @param _maxUnlock El límite de desbloqueo del periodo.
     */
    function calculateUnlock(uint256 _alpha, uint256 _idp, uint256 _maxUnlock) 
        public 
        pure 
        returns (uint256) 
    {
        // 1. Componente IDP (Porcentaje Base de Desbloqueo)
        uint256 idpBasePercent; 
        
        // IDP >= 100 -> 75% | IDP > 66 -> 30% | else -> 0%
        if (_idp >= 100) {
            idpBasePercent = 75; 
        } else if (_idp > 66) {
            idpBasePercent = 30; 
        } else {
            idpBasePercent = 0;
        }

        // 2. Componente LCL (Factor de Ajuste: 0.8x o 1.0x)
        uint256 lclAdjustment; 
        
        // Alpha < 100 (0.8x) | Alpha >= 100 (1.0x)
        if (_alpha < 100) {
            lclAdjustment = 80; // 0.8x
        } else {
            lclAdjustment = 100; // 1.0x
        }
        
        // Cálculo Final: FinalUnlock = MaxUnlock * (IDP %) * (LCL Adjust)
        
        // Aplica el factor IDP (dividiendo por 100)
        uint256 rawUnlock = (_maxUnlock * idpBasePercent) / 100;
        
        // Aplica el factor LCL (dividiendo por 100)
        uint256 finalUnlock = (rawUnlock * lclAdjustment) / 100; 
        
        return finalUnlock;
    }

    /**
     * @notice Ejecuta el cálculo, desbloquea y acuña tokens al destinatario.
     * @dev Requiere validación del LinealQorum Multisig
     */
    function unlockAndMint(address _recipient) 
        public 
        onlySigner
        whenNotPaused 
    {
        bytes32 txHash = keccak256(abi.encodePacked(
            "unlockAndMint",
            _recipient,
            actionNonce["unlockAndMint"]
        ));

        if (_confirmAction(txHash, "unlockAndMint")) {
            require(remainingSupply > 0, "Vesting completed");

            // 1. Leer las métricas seguras del adaptador
            (uint256 _alpha, uint256 _idp) = metricsAdapter.getMetrics(); 

            // 2. Aplicar validación de emisión (Condición LCL)
            require(_alpha >= 95, "LCL: Liquidez insuficiente (alpha < 0.95).");
            
            // 3. Aplicar validación de desbloqueo (Condición IDP)
            require(_idp >= 66, "IDP: Desempeno bajo (IDP < 0.66).");

            // 4. Calcular el monto final de desbloqueo
            uint256 unlockAmount = calculateUnlock(_alpha, _idp, maxUnlockPerPeriod);
            
            // Asegurar que no se exceda el suministro restante
            if (unlockAmount > remainingSupply) {
                unlockAmount = remainingSupply;
            }

            // 5. Liberar tokens desde la reserva
            if (unlockAmount > 0) {
                POPCORNS.releaseFromReserve(_recipient, unlockAmount); 
                remainingSupply -= unlockAmount;
            }

            emit UnlockExecuted(unlockAmount, _alpha, _idp);
        }
    }
}