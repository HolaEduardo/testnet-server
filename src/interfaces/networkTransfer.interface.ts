/**
 * Interfaz para la petición de registrar una transferencia en NetWorkTransferContract.
 * Corresponde a la función logTransfer(address _to, uint256 _amount, bytes32 _referenceHash, string _secret).
 */
export interface LogTransferRequest {
  /** Dirección del destinatario (address) */
  to: `0x${string}`;
  /** Monto de la transferencia en wei/s unidades mínimas (uint256). En API puede enviarse como string para evitar pérdida de precisión. */
  amount: bigint | string;
  /** Hash de referencia bancaria o ID de transacción externa (bytes32, hex) */
  referenceHash: `0x${string}`;
  /** Secreto para la validación post-cuántica */
  secret: string;
}

/**
 * DTO completo para crear una transacción de red desde el endpoint (incluye token de sesión).
 */
export interface CreateNetworkTransferDto {
  tokenId: string;
  body: LogTransferRequest;
}
