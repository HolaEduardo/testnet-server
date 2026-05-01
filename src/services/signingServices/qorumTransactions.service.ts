import { Injectable, Logger } from '@nestjs/common';
import {WalletService} from '../walletServices/wallet.service';
import ArtifactsService from '../artifactServices/artifacts.service';
import OperationSenderService from './operationSender.service';
import { coreContracts } from '../../../quorum-sdk/src/typescipt';
import { encodeFunctionData, decodeFunctionResult } from 'viem';
import { ConnectedWallet } from '../../interfaces/wallet.interface';

@Injectable()
export class QorumTransactionsService {
  private readonly logger = new Logger(QorumTransactionsService.name);
  private serverWallet: ConnectedWallet;
  private isInitialized = false;
  private readonly contractAddress = coreContracts.AdministrativeAuthorizationTransferContract as `0x${string}`;

  constructor(
    private readonly walletService: WalletService,
    private readonly artifactsService: ArtifactsService,
    private readonly operationSenderService: OperationSenderService,
  ) {}

  private async _ensureInitialized() {
    if (this.isInitialized) return;
    this.isInitialized = true;
  }

  /**
   * Obtiene el estado detallado de una transacción desde el contrato
   */
  async getTransactionStatus(txId: string) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('AdministrativeAuthorizationContract');
    
    try {
      // Llamada a getTransactionStatus(bytes32)
      const data = await this.serverWallet.publicClient.readContract({
        address: this.contractAddress,
        abi: artifact.abi,
        functionName: 'getTransactionStatus',
        args: [txId],
      });

      // data es [exists, executed, adminSignatures, adminMultiSigComplete, staticMultiSigComplete, canExecute, to, amount]
      const [exists, executed, adminSignatures, adminMultiSigComplete, staticMultiSigComplete, canExecute, to, amount] = data as any[];

      // También necesitamos obtener la data base de la transacción (referenceHash, timestamp, etc)
      const txData = await this.serverWallet.publicClient.readContract({
        address: this.contractAddress,
        abi: artifact.abi,
        functionName: 'transactions',
        args: [txId],
      });

      // struct QorumTransaction { to, amount, referenceHash, createdBy, timestamp, expiresAt, executed, cancelled, ... }
      const [,, referenceHash, createdBy, timestamp, expiresAt, , cancelled] = txData as any[];

      return {
        id: txId,
        exists,
        executed,
        cancelled,
        adminSignatures: Number(adminSignatures),
        adminMultiSigComplete,
        staticMultiSigComplete,
        canExecute,
        to,
        amount: amount.toString(),
        referenceHash,
        createdBy,
        timestamp: Number(timestamp),
        expiresAt: Number(expiresAt),
      };
    } catch (error) {
      this.logger.error(`Error getting status for tx ${txId}: ${error.message}`);
      throw error;
    }
  }

  /**
   * Propone una nueva transacción administrativa
   */
  async createTransaction(wallet: ConnectedWallet | undefined, dto: any) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('AdministrativeAuthorizationContract');

    const data = encodeFunctionData({
      abi: artifact.abi,
      functionName: 'createTransaction',
      args: [
        dto.to,
        BigInt(dto.amount),
        dto.referenceHash,
        dto.administrativeAuthorizers,
      ],
    });

    const calls = [{ to: this.contractAddress, data, value: 0n }];
    const receipt = await this.operationSenderService.sendServerOperations(calls, wallet);

    return {
      userOperationHash: receipt.userOpHash,
      transactionHash: receipt.receipt.transactionHash,
    };
  }

  /**
   * Autoriza una transacción
   */
  async authorizeTransaction(txId: string, wallet: any) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('AdministrativeAuthorizationContract');

    const data = encodeFunctionData({
      abi: artifact.abi,
      functionName: 'authorizeTransaction',
      args: [txId],
    });

    const calls = [{ to: this.contractAddress, data, value: 0n }];
    const receipt = await this.operationSenderService.sendServerOperations(calls, wallet);

    return {
      userOperationHash: receipt.userOpHash,
      transactionHash: receipt.receipt.transactionHash,
    };
  }

  /**
   * Cancela una transacción
   */
  async cancelTransaction(wallet: ConnectedWallet | undefined, txId: string) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('AdministrativeAuthorizationContract');

    const data = encodeFunctionData({
      abi: artifact.abi,
      functionName: 'cancelTransaction',
      args: [txId],
    });

    const calls = [{ to: this.contractAddress, data, value: 0n }];
    const receipt = await this.operationSenderService.sendServerOperations(calls, wallet);

    return {
      userOperationHash: receipt.userOpHash,
      transactionHash: receipt.receipt.transactionHash,
    };
  }

  /**
   * Obtiene los IDs de las transacciones recientes
   */
  async getTransactionIds(from: number, to: number) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('AdministrativeAuthorizationContract');

    try {
      const count = await this.serverWallet.publicClient.readContract({
        address: this.contractAddress,
        abi: artifact.abi,
        functionName: 'getTransactionCount',
      }) as bigint;

      if (count === 0n) return [];

      const end = Number(count) - 1;
      const start = Math.max(0, end - 10); // Últimas 10 por defecto

      const ids = await this.serverWallet.publicClient.readContract({
        address: this.contractAddress,
        abi: artifact.abi,
        functionName: 'getTransactionIds',
        args: [BigInt(start), BigInt(end)],
      });

      return (ids as string[]).reverse(); // Más recientes primero
    } catch (error) {
      this.logger.error(`Error getting transaction ids: ${error.message}`);
      return [];
    }
  }
}
