import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { type Abi, encodeFunctionData, type Hex, decodeErrorResult } from 'viem';
import { WalletService } from '../walletServices/wallet.service';
import { ConnectedWallet } from 'src/interfaces/wallet.interface';
import { zeroAddress } from 'viem';
import { verifyMessage } from 'viem';
// NO TOCAR, ES ESTANDAR DE DESARROLLO, USAR COMO GUÍA.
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
export class SignerService implements OnModuleInit {
  private readonly logger = new Logger(SignerService.name);
  private walletServer: ConnectedWallet;

  constructor(private walletService: WalletService) { }

  async onModuleInit() { }

  /**
   * DEPLOY ACCOUNT: Despliega la Smart Account del usuario si no lo está.
   */
  async deployAccount(tokenId: string) {
    const userWallet = await this.walletService.userConnectWithToken(tokenId);

    if (userWallet.isDeployed) {
      this.logger.log(`🔍 SmartAccount already deployed for user: ✅`);
      const signedMessage = await userWallet.smartAccount.signMessage({
        message: 'SmartAccount already deployed',
      });
      this.logger.log(`📩 Signed message with SmartAccount: ${signedMessage}`);

      // Usa:
      const isValid = await userWallet.publicClient.verifyMessage({
        address: userWallet.smartAccount.address,
        message: 'SmartAccount already',
        signature: signedMessage,
      });
      return { status: 'already_deployed', signedMessage: signedMessage, address: userWallet.smartAccount.address };
    }

    this.logger.log(`❌ SmartAccount not deployed for user. Starting deployment...`, userWallet.smartAccount);

    const userOperationHash = await userWallet.bundlerClient.sendUserOperation({
      account: userWallet.smartAccount,
      calls: [{ to: zeroAddress }],
    })

    this.logger.log(`⏳ Deploy UserOp Sent. Hash: ${userOperationHash}. Waiting...`);
    const receipt = await userWallet.bundlerClient.waitForUserOperationReceipt({
      hash: userOperationHash,
      timeout: 180000,
    });

    return {
      status: 'deployed',
      address: userWallet.smartAccount.address,
      userOperationHash: userOperationHash,
      transactionHash: receipt.receipt.transactionHash,
    };
  }

  /**
   * SERVICIO USER OPERATION (Smart Account)
   * Utilizado para Core, Mocks, Productos y Roles.
   */
  async executeUserOp(userWallet: ConnectedWallet, dto: { calls: CallParams[]; operationName?: string }) {
    try {

      this.logger.log(
        `📍 User SmartAccount Address: ${userWallet.smartAccount.address}`,
      );

      // Verificar si la SmartAccount está desplegada
      const calls = dto.calls.map((c) => ({
        to: c.to,
        data: encodeFunctionData({
          abi: c.abi,
          functionName: c.functionName,
          args: c.args,
        }),
        value: c.value ? BigInt(c.value) : 0n,
      }));

      // DEBUG: Mostrar información antes de enviar
      this.logger.log(`Sending UserOp for User: ${userWallet.smartAccount.address}`);

      const userOpHash = await userWallet.bundlerClient.sendUserOperation({
        account: userWallet.smartAccount,
        calls,
        verificationGasLimit: 200_000n,
        callGasLimit: 500_000n,
      });
      this.logger.log(
        `UserOp Sent. Hash: ${userOpHash}. Waiting for receipt...`,
      );

      // Polling manual cada 30 segundos para dar feedback
      const TIMEOUT_MS = 180000;
      const POLL_INTERVAL_MS = 30000;
      const startTime = Date.now();
      let receipt: UserOpReceipt | null = null;
      let attempts = 0;

      while (Date.now() - startTime < TIMEOUT_MS) {
        attempts++;
        try {
          receipt =
            await userWallet.bundlerClient.getUserOperationReceipt({
              hash: userOpHash,
            });
          if (receipt) {
            this.logger.log(
              `UserOp Confirmed in tx: ${receipt.receipt.transactionHash}`,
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
          `Timeout esperando confirmación de UserOp ${userOpHash} después de ${TIMEOUT_MS / 1000}s`,
        );
      }

      return {
        userOperationHash: userOpHash,
        transactionHash: receipt.receipt.transactionHash,
      };
    } catch (error: unknown) {
      const errorMessage =
        error instanceof Error ? error.message : 'Unknown error';
      console.log(errorMessage);
      throw error;
    }
  }

  /**
   * INTENT SERVICE: Guarda la firma/intención del usuario en el orquestador maestro
   * SIN ejecutarla inmediatamente en la blockchain. Actúa como el Mempool Privado.
   */
  async saveUserIntent(tokenId: string, dto: { calls: CallParams[]; operationName?: string }) {
    try {
      const userWallet = await this.walletService.userConnectWithToken(tokenId);

      this.logger.log(
        `Guardando Intención (Intent) para User: ${userWallet.smartAccount.address}`,
      );

      // Verificamos si la SmartAccount está desplegada (opcional, pero buena práctica)
      if (!userWallet.isDeployed) {
        this.logger.log(`🔍 SmartAccount not deployed. Triggering deployment first...`);
        await this.deployAccount(tokenId);
      }

      // Codificamos las llamadas para enviar la data estructurada al webhook
      const calls = dto.calls.map((c) => ({
        to: c.to,
        data: encodeFunctionData({
          abi: c.abi,
          functionName: c.functionName,
          args: c.args,
        }),
        value: c.value ? BigInt(c.value) : 0n,
      }));

      // Firmamos el mensaje para probar la identidad real del Smart Account
      // Esto genera el Hash de la intención que se guardará con persistencia
      const payloadString = JSON.stringify({ calls, operation: dto.operationName || 'pending_intent' });
      const signature = await userWallet.smartAccount.signMessage({
        message: payloadString,
      });

      // A diferencia de executeUserOp, NO lo enviamos al bundlerClient.
      // Lo enviamos a la Base de Datos (Webhook) para esperar el Quórum.
      const intentPayload = {
        smartAccountAddress: userWallet.smartAccount.address,
        operationName: dto.operationName || 'pending_intent',
        signature: signature, // El Hash / Firma real criptográfica
        calls: calls,
        timestamp: new Date().toISOString()
      };

      try {
        await fetch('https://verify.diggitaly.cl/webhook-test/blockchain/operation/calls', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
          },
          body: JSON.stringify(intentPayload),
        });
        this.logger.log('Intención y Hash persistidos exitosamente en verify.diggitaly.cl');
      } catch (webhookError) {
        this.logger.error(`Error guardando intención en verify.diggitaly.cl: ${webhookError}`);
        throw new Error('No se pudo persistir el hash/intención en el orquestador central.');
      }

      return {
        status: 'intent_saved',
        message: 'Firma guardada en el orquestador central (Pendiente de Quórum)',
        intentPayload
      };
    } catch (error: unknown) {
      const errorMessage =
        error instanceof Error ? error.message : 'Unknown error';
      console.log(errorMessage);
      throw error;
    }
  }
}
