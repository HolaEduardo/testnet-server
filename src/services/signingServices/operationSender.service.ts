import { BundlerClient } from '../../types/wallet.types';
import { ConnectedWallet } from '../../interfaces/wallet.interface';
import { Injectable, Logger } from '@nestjs/common';
import {WalletService} from '../walletServices/wallet.service';
import { type Abi, encodeFunctionData, type Hex } from 'viem';

interface CallParams {
  to: Hex;
  abi: Abi;
  functionName: string;
  args?: unknown[];
  value?: string | number | bigint;
}

interface UserOpReceipt {
  receipt: {
    transactionHash: Hex;
  };
}

@Injectable()
class OperationSenderService {
  private readonly logger = new Logger(OperationSenderService.name);

  constructor(private readonly walletService: WalletService) {}

  async sendOperations(
    wallet: ConnectedWallet,
    bundlerClient: BundlerClient,
    allCalls: any[] = [],
  ) {
    const userOpHash = await bundlerClient.sendUserOperation({
      account: wallet.smartAccount,
      calls: allCalls,
    });

    return await bundlerClient.waitForUserOperationReceipt({
      hash: userOpHash,
    });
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
   * Ejecuta UserOperation directamente desde un servicio
   * Sin necesidad de pasar por el controller
   */
  async executeFromService(wallet: ConnectedWallet | any, calls: CallParams[], operationName?: string) {
    try {
      if (!wallet.exists) {
        throw new Error(`Wallet not found for server`);
      }

      this.logger.log(`📍 SmartAccount: ${wallet.smartAccount.address}`);

      // Verificar si la SmartAccount está desplegada
      if (!wallet.isDeployed) {
        this.logger.log('🔄 Deploying SmartAccount first...');
        const deployOpHash = await wallet.bundlerClient.sendUserOperation(
          {
            account: wallet.smartAccount,
            calls: [
              {
                to: wallet.smartAccount.address,
                data: '0x' as `0x${string}`,
                value: 0n,
              },
            ],
          },
        );
        this.logger.log(`⏳ Deploy UserOp: ${deployOpHash}`);
        await wallet.bundlerClient.waitForUserOperationReceipt({
          hash: deployOpHash,
          timeout: 180000,
        });
        this.logger.log('✅ SmartAccount deployed');
      }

      // Encodear las calls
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

      const userOpHash = await wallet.bundlerClient.sendUserOperation({
        account: wallet.smartAccount,
        calls: encodedCalls,
      });

      this.logger.log(`⏳ UserOp Hash: ${userOpHash}`);

      // Esperar confirmación con polling
      const TIMEOUT_MS = 180000;
      const POLL_INTERVAL_MS = 30000;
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
              `✅ Confirmed in tx: ${receipt.receipt.transactionHash}`,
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

      return {
        userOperationHash: userOpHash,
        transactionHash: receipt.receipt.transactionHash,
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

export default OperationSenderService;
