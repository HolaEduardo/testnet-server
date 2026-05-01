import { Injectable, Logger } from '@nestjs/common';
import { WalletClient } from 'viem';
import { baseSepolia } from 'viem/chains';

import { WalletService } from '../walletServices/wallet.service';
import { ReputationArtifactsService } from './reputationArtifacts.service';
import DeployService from '../deployService/deploy.service';
import OperationSenderService from '../signingServices/operationSender.service';
import { Artifact } from '../../interfaces/artifacts.interface';
import { ConnectedWallet } from '../../interfaces/wallet.interface';

/**
 * @service ReputationContractsService
 * @notice Orquesta el despliegue del ReputationNFT via DeployFactory (SmartAccount / UserOp).
 *
 * IMPORTANTE: El sistema NO usa EOA directamente — toda operación post-bootstrap
 * pasa por SmartAccount (ERC-4337) para mantener la resistencia post-cuántica.
 *
 * FLUJO:
 * 1. Verifica que DeployFactory esté desplegado en la dirección proporcionada.
 * 2. Calcula la dirección CREATE2 del ReputationNFT.
 * 3. Si ya está desplegado, retorna status 'completed'.
 * 4. Si no está desplegado, retorna las `calls` para que el caller las ejecute
 *    via OperationSenderService (SmartAccount UserOp).
 */
@Injectable()
export class ReputationContractsService {
  private readonly logger = new Logger(ReputationContractsService.name);

  private serverWallet: ConnectedWallet;
  private signers: any[];
  private isInitialized = false;

  constructor(
    private readonly walletService: WalletService,
    private readonly reputationArtifactsService: ReputationArtifactsService,
    private readonly deployService: DeployService,
    private readonly operationSenderService: OperationSenderService,
  ) {}

  // ─────────────────────────────────────────────────────────
  // INIT
  // ─────────────────────────────────────────────────────────

  private async _ensureInitialized() {
    if (this.isInitialized) return;
    this.logger.log('Initializing ReputationContractsService...');
    this.isInitialized = true;
    this.logger.log('ReputationContractsService initialized.');
  }

  // ─────────────────────────────────────────────────────────
  // HELPER: BigInt serializer
  // ─────────────────────────────────────────────────────────

  private serializeBigInt(obj: any): any {
    if (obj === null || obj === undefined) return obj;
    if (typeof obj === 'bigint') return obj.toString();
    if (Array.isArray(obj)) return obj.map((i) => this.serializeBigInt(i));
    if (typeof obj === 'object') {
      const out: any = {};
      for (const key in obj) {
        if (obj.hasOwnProperty(key)) out[key] = this.serializeBigInt(obj[key]);
      }
      return out;
    }
    return obj;
  }

  // ─────────────────────────────────────────────────────────
  // DEPLOY REPUTATION NFT
  // ─────────────────────────────────────────────────────────

  /**
   * @notice Prepara el despliegue del ReputationNFT via DeployFactory.
   *
   * Retorna `{ status: 'pending', calls }` para que el caller ejecute via
   * OperationSenderService.sendServerOperations(calls) (SmartAccount UserOp).
   *
   * @param deployFactoryAddress  Dirección del DeployFactory ya desplegado.
   * @param guardianAddress       Dirección del GuardianCouncil.
   * @param zkVerifierAddress     Dirección del Groth16Verifier.
   * @param threshold             Firmas requeridas (ej: 3 de 4).
   */
  async deployReputationNFT(
    deployFactoryAddress: `0x${string}`,
    guardianAddress: `0x${string}`,
    threshold: number = 3,
    wallet: ConnectedWallet | any
  ) {
    await this._ensureInitialized();

    // ─── Cargar artifacts ───────────────────────────────────

    // DeployFactory: lectura directa desde artifacts compilados
    const deployFactoryArtifact = await (async () => {
      const fs = await import('fs/promises');
      const nodePath = await import('path');
      const p = nodePath.join(
        process.cwd(),
        'artifacts', 'contracts', 'core',
        'DeployFactory.sol', 'DeployFactory.json',
      );
      const raw = JSON.parse(await fs.readFile(p, 'utf-8'));
      return { abi: raw.abi, bytecode: raw.bytecode as `0x${string}` };
    })();

    // ReputationNFT: desde su servicio dedicado
    const reputationArtifact = this.reputationArtifactsService.getArtifact();

    // ─── Preparar signers (SmartAccounts de las IAs) ────────

    const wallets = this.signers[0];
    const signerAddresses: `0x${string}`[] = wallets.map(
      (w: any) => w?.wallet as `0x${string}`,
    );

    this.logger.log(`👥 Signers: ${signerAddresses.join(', ')}`);
    this.logger.log(`🛡️  Guardian: ${guardianAddress}`);
    this.logger.log(`🔢 Threshold: ${threshold}/${signerAddresses.length}`);

    // ─── PASO 1: Verificar que DeployFactory existe ─────────

    const factoryCode = await this.serverWallet.publicClient.getBytecode({
      address: deployFactoryAddress,
    });

    if (!factoryCode || factoryCode === '0x') {
      this.logger.error(
        `❌ DeployFactory not found at ${deployFactoryAddress}. Deploy core contracts first.`,
      );
      return {
        error: 'DeployFactory not deployed. Run deployCoreContracts() first.',
        deployFactoryAddress,
      };
    }

    this.logger.log(`✅ DeployFactory found: ${deployFactoryAddress}`);

    // ─── PASO 2: Calcular dirección CREATE2 del ReputationNFT ─

    const reputationContract = this.deployService.encodeContract({
      artifact: reputationArtifact as Artifact,
      args: [signerAddresses, threshold],
      nameContract: 'ReputationNFT',
      deployFactoryAddress,
    });

    this.logger.log(
      `📍 ReputationNFT CREATE2 address: ${reputationContract.address}`,
    );

    // ─── PASO 3: Verificar si ya está desplegado ────────────

    const reputationCode = await this.serverWallet.publicClient.getBytecode({
      address: reputationContract.address as `0x${string}`,
    });

    const isDeployed = !!(reputationCode && reputationCode !== '0x');

    this.logger.log(
      `ReputationNFT deployed: ${isDeployed ? '✅' : '❌'} (${reputationContract.address})`,
    );

    if (isDeployed) {
      this.logger.log('✅ ReputationNFT already deployed!');
      return this.serializeBigInt({
        status: 'completed',
        contracts: {
          DeployFactory: deployFactoryAddress,
          ReputationNFT: reputationContract.address,
        },
      });
    }

    // ─── PASO 4: Retornar calls para desplegar via SmartAccount UserOp ─
    //
    // El caller debe ejecutar estas calls via:
    //   operationSenderService.sendServerOperations(calls)
    //
    // Esto usa el SmartAccount del servidor — nunca EOA.

    this.logger.log('🔄 Preparing ReputationNFT deployment via DeployFactory (SmartAccount)...');

    const calls = [
      {
        to: deployFactoryAddress,
        abi: deployFactoryArtifact.abi,
        functionName: 'deploy',
        args: [reputationContract.bytecode, reputationContract.salt],
      },
    ];

    return this.serializeBigInt({
      status: 'pending',
      nextContract: 'ReputationNFT',
      address: reputationContract.address,
      deployFactoryAddress,
      calls,
    });
  }

  // ─────────────────────────────────────────────────────────
  // DEPLOY AND EXECUTE (auto)
  // ─────────────────────────────────────────────────────────

  /**
   * @notice Prepara y ejecuta el despliegue automáticamente via SmartAccount UserOp.
   * Llama a deployReputationNFT() y si hay calls pendientes las envía
   * via OperationSenderService (nunca EOA).
   */
  async deployAndExecute(
    deployFactoryAddress: `0x${string}`,
    guardianAddress: `0x${string}`,
    threshold: number = 3,
    wallet: ConnectedWallet | any,
  ) {
    const result = await this.deployReputationNFT(
      deployFactoryAddress,
      guardianAddress,
      threshold,
        undefined
    );

    if ((result as any).error) return result;

    if ((result as any).status === 'completed') {
      this.logger.log('✅ ReputationNFT already deployed — nothing to execute.');
      return result;
    }

    // Ejecutar las calls via SmartAccount UserOp
    this.logger.log('🚀 Executing ReputationNFT deploy via SmartAccount...');
    const receipt = await this.operationSenderService.sendServerOperations(
        wallet,
      (result as any).calls,
    );

    return this.serializeBigInt({
      ...(result as any),
      status: 'deployed',
      receipt,
    });
  }
}
