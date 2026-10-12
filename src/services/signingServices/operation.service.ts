import { ConnectedEoaWallet, ConnectedWallet } from '../../interfaces/wallet.interface';
import { forwardRef, Inject, Injectable, Logger } from '@nestjs/common';
import {WalletService} from '../walletServices/wallet.service';
import { type Abi, encodeFunctionData, type Hex } from 'viem';
import ArtifactsService from '../artifactServices/artifacts.service';

export interface UserOpReceipt {
  receipt: {
    transactionHash: Hex;
  };
}

@Injectable()
export class OperationService {
  private readonly logger = new Logger(OperationService.name);

  constructor(
    private readonly artifactsService: ArtifactsService,
    @Inject(forwardRef(() => WalletService))
    private readonly walletService: WalletService,
  ) {}

  async sendOperations(
    wallet: ConnectedWallet,
    allCalls: any[] = [],
  ) {

    const userOpHash = await wallet.bundlerClient.sendUserOperation({
      account: wallet.smartAccount,
      calls: allCalls,
    });


    // Esperar confirmación con polling
    const TIMEOUT_MS = 180000;
    const POLL_INTERVAL_MS = 2000;
    const startTime = Date.now();
    let receipt: UserOpReceipt | null = null;
    let attempts = 0;

    while (Date.now() - startTime < TIMEOUT_MS) {
      attempts++;
      try {
        receipt = await wallet.bundlerClient.getUserOperationReceipt({
          hash: userOpHash,
        });
        if (receipt) {
          this.logger.log(
            `Confirmed in tx: ${receipt.receipt.transactionHash}`,
          );
          break;
        }
      } catch (e: unknown) {
        const errorMessage =
          e instanceof Error ? e.message : 'UserOp not yet confirmed';
        this.logger.debug(`Polling attempt ${attempts}: ${errorMessage}`);
      }

      await new Promise((r) => setTimeout(r, POLL_INTERVAL_MS));
    }

    if (!receipt) {
      throw new Error(
        `Timeout waiting for UserOp ${userOpHash} after ${TIMEOUT_MS / 1000}s`,
      );
    }
    return receipt;

  }



  async sendServerOperations(allCalls: any[] = [], wallet: ConnectedWallet | any) {
    const userOpHash = await wallet.bundlerClient.sendUserOperation({
      account: wallet.smartAccount,
      calls: allCalls,
    });

    return await wallet.bundlerClient.waitForUserOperationReceipt({
      hash: userOpHash,
    });
  }

  /**
   * Envía las llamadas directamente como transacciones EOA (sin bundler/UserOp).
   * Requiere que `wallet.walletClient` esté configurado con `wallet.account` (viem Account/EOA).
   * Ejecuta las calls secuencialmente y espera cada receipt antes de la siguiente,
   * para evitar problemas de nonce en paralelo.
   */
  async sendEOAOperations(
    wallet: ConnectedEoaWallet,
    allCalls: { to: Hex; data: Hex; value?: bigint }[] = [],
  ) {
    const receipts: { transactionHash: Hex }[] = [];

    for (const call of allCalls) {
      const txHash = await wallet.walletClient.sendTransaction({
        account: wallet.eoaAccount,
        to: call.to,
        data: call.data,
        value: call.value ?? 0n,
        chain: undefined,
      });

      const receipt = await wallet.publicClient.waitForTransactionReceipt({
        hash: txHash,
      });

      if (receipt.status !== 'success') {
        throw new Error(`EOA tx ${txHash} revertida (status: ${receipt.status})`);
      }

      this.logger.log(`Confirmed in tx: ${receipt.transactionHash}`);
      receipts.push({ transactionHash: receipt.transactionHash });
    }

    // Mantenemos la forma de UserOpReceipt para no romper a quien consuma execute()
    return { receipt: receipts[receipts.length - 1] };
  }

  async readState(authHeader: string, args: any, contractName: string, contractAddress: any, functionName?: string) {
    const wallet = await this.walletService.userConnectWithEoa(authHeader);
    const artifact = await this.artifactsService.getArtifactByName(contractName);
    const response = await  wallet.publicClient.readContract({
      address: contractAddress as `0x${string}`,
      abi: artifact.abi,
      functionName: functionName,
      args: args,
    });

    const bigint = this.serializeBigInt(response);
    return bigint;

  }

  private serializeBigInt(value: unknown): unknown {
    if (typeof value === 'bigint') {
      return value.toString();
    }
    if (Array.isArray(value)) {
      return value.map((v) => this.serializeBigInt(v));
    }
    if (value !== null && typeof value === 'object') {
      return Object.fromEntries(
        Object.entries(value).map(([k, v]) => [k, this.serializeBigInt(v)]),
      );
    }
    return value;
  }
  /**
   * Ejecuta UserOperation directamente desde un servicio
   * Sin necesidad de pasar por el controller
   */
  async execute(apiKey: string, authHeader: string , args: any[], contractName: string, contractAddress: any, operationName?: string) {
    try {
      const artifact = await this.artifactsService.getArtifactByName(contractName);

      const calls = [{
        to: contractAddress as `0x${string}`,
        abi: artifact.abi,
        functionName: operationName,
        args: args,
        value: 0n,
      }];

      const wallet = await this.walletService.userConnectWithToken(authHeader);
      const microServiceWallet = await this.walletService.userConnectWithToken(apiKey);
      const serverWallet = await this.walletService.getServerWallet();
      this.logger.log(`SmartAccount: ${wallet.smartAccount.address}`);
      this.logger.log(`SmartAccount: ${microServiceWallet.smartAccount.address}`);
      this.logger.log(`SmartAccount: ${serverWallet.smartAccount.address}`);
      const encodedCalls = calls.map((c) => ({
        to: c.to,
        data: encodeFunctionData({
          abi: c.abi,
          functionName: c.functionName,
          args: c.args,
        }),
        value: c.value ? BigInt(c.value) : 0n,
      }));

      // Enviar UserOperation
      this.logger.log(
        `📦 Sending UserOp with ${encodedCalls.length} call(s)${operationName ? ` (${operationName})` : ''}...`,
      );

      const receipt = await this.sendOperations(wallet, encodedCalls);
      const microServiceReceipt = await this.sendOperations(microServiceWallet, encodedCalls);
      const serverWalletReceipt = await this.sendOperations(serverWallet, encodedCalls);
      return [
      receipt.receipt.transactionHash,
       microServiceReceipt.receipt.transactionHash,
     serverWalletReceipt.receipt.transactionHash
      ];
    } catch (error: unknown) {
      const errorMessage =
        error instanceof Error ? error.message : 'Unknown error';
      const errorStack = error instanceof Error ? error.stack : undefined;
      this.logger.error(errorMessage);
      if (errorStack) this.logger.error(errorStack);
      throw error;
    }
  }

  /**
   * Ejecuta UserOperation directamente desde un servicio
   * Sin necesidad de pasar por el controller
   */
  async executeOnlyServers(authHeader: string , args: any[], contractName: string, contractAddress: any, operationName?: string) {
    try {
      const artifact = await this.artifactsService.getArtifactByName(contractName);

      const calls = [{
        to: contractAddress as `0x${string}`,
        abi: artifact.abi,
        functionName: operationName,
        args: args,
        value: 0n,
      }];

      const wallet = await this.walletService.userConnectWithToken(authHeader);
      const serverWallet = await this.walletService.getServerWallet();
      this.logger.log(`SmartAccount: ${wallet.smartAccount.address}`);
      this.logger.log(`SmartAccount: ${microServiceWallet.smartAccount.address}`);
      this.logger.log(`SmartAccount: ${serverWallet.smartAccount.address}`);
      const encodedCalls = calls.map((c) => ({
        to: c.to,
        data: encodeFunctionData({
          abi: c.abi,
          functionName: c.functionName,
          args: c.args,
        }),
        value: c.value ? BigInt(c.value) : 0n,
      }));

      // Enviar UserOperation
      this.logger.log(
        `📦 Sending UserOp with ${encodedCalls.length} call(s)${operationName ? ` (${operationName})` : ''}...`,
      );

      const receipt = await this.sendOperations(wallet, encodedCalls);
      const microServiceReceipt = await this.sendOperations(microServiceWallet, encodedCalls);
      const serverWalletReceipt = await this.sendOperations(serverWallet, encodedCalls);
      return [
      receipt.receipt.transactionHash,
       microServiceReceipt.receipt.transactionHash,
     serverWalletReceipt.receipt.transactionHash
      ];
    } catch (error: unknown) {
      const errorMessage =
        error instanceof Error ? error.message : 'Unknown error';
      const errorStack = error instanceof Error ? error.stack : undefined;
      this.logger.error(errorMessage);
      if (errorStack) this.logger.error(errorStack);
      throw error;
    }
  }
 /**
   * Ejecuta UserOperation directamente desde un servicio
   * Sin necesidad de pasar por el controller
   */
  async executeTransaction(authHeader: string , args: any[], contractName: string, contractAddress: any, operationName?: string) {
    try {
      const artifact = await this.artifactsService.getArtifactByName(contractName);

      const calls = [{
        to: contractAddress as `0x${string}`,
        abi: artifact.abi,
        functionName: operationName,
        args: args,
        value: 0n,
      }];

      const wallet = await this.walletService.userConnectWithToken(authHeader);
      this.logger.log(`SmartAccount: ${wallet.smartAccount.address}`, args, contractAddress, contractName);
      const encodedCalls = calls.map((c) => ({
        to: c.to,
        data: encodeFunctionData({
          abi: c.abi,
          functionName: c.functionName,
          args: c.args,
        }),
        value: c.value ? BigInt(c.value) : 0n,
      }));

      // Enviar UserOperation
      this.logger.log(
        `📦 Sending UserOp with ${encodedCalls.length} call(s)${operationName ? ` (${operationName})` : ''}...`,
      );

      const receipt = await this.sendOperations(wallet, encodedCalls);
      return [
      receipt.receipt.transactionHash,
      ];
    } catch (error: unknown) {
      const errorMessage =
        error instanceof Error ? error.message : 'Unknown error';
      const errorStack = error instanceof Error ? error.stack : undefined;
      this.logger.error(errorMessage);
      if (errorStack) this.logger.error(errorStack);
      throw error;
    }
  }

  async executeEOA(authHeader: string, args: any[], contractName: string, contractAddress: any, functionName?: string) {
    try {
      const artifact = await this.artifactsService.getArtifactByName(contractName);

      const wallet = await this.walletService.userConnectWithEoa(authHeader);
      this.logger.log(`EOA: ${wallet.eoaAccount.address}`);

      const data = encodeFunctionData({
        abi: artifact.abi,
        functionName: functionName,
        args: args,
      });

      const calls = [{
        to: contractAddress as `0x${string}`,
        data,
        value: 0n,
      }];

      this.logger.log(
        `📦 Sending EOA tx${functionName ? ` (${functionName})` : ''}...`,
      );

      const result = await this.sendEOAOperations(wallet, calls);
      return {
        transactionHash: result.receipt.transactionHash,
      };
    } catch (error: unknown) {
      const errorMessage =
        error instanceof Error ? error.message : 'Unknown error';
      const errorStack = error instanceof Error ? error.stack : undefined;
      this.logger.error(errorMessage);
      if (errorStack) this.logger.error(errorStack);
      throw error;
    }
  }
}