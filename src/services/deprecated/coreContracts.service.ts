import { WalletService }  from '../walletServices/wallet.service';
import { baseSepolia } from 'viem/chains';
import { Artifact, ArtifactList } from '../../interfaces/artifacts.interface';
import { ContractInterface } from '../../interfaces/contract.interfaces';
import { ConnectedWallet } from '../../interfaces/wallet.interface';
import { TransactionReceipt, WalletClient } from 'viem';
import { Injectable, Logger } from '@nestjs/common';
import ArtifactsService from '../artifactServices/artifacts.service';
import DeployService from '../deployService/deploy.service';

@Injectable()
export class CoreContractsService {
  private readonly logger = new Logger(CoreContractsService.name);
  private deployArtifact: Artifact;
  private deployContractAddress: TransactionReceipt;
  private verifierContractAddress: TransactionReceipt;
  private artifactList: ArtifactList[];
  private contractResult: ContractInterface[] = [];
  private currentContract: ContractInterface;
  private serverWallet: ConnectedWallet;
  private signers: any[];
  private isInitialized = false;

  constructor(
    private readonly walletService: WalletService,
    private readonly artifactsService: ArtifactsService,
    private readonly deployService: DeployService,
  ) {}

  private async _ensureInitialized() {
    if (this.isInitialized) return;
    this.logger.log('Initializing CoreContractsService...');
    this.deployArtifact =
      await this.artifactsService.getArtifactByName('DeployFactory');
    this.artifactList = this.artifactsService.getAllArtifacts();
    this.isInitialized = true;
    this.logger.log('CoreContractsService initialized successfully');
  }

  // Helper para convertir BigInt a string recursivamente
  private serializeBigInt(obj: any): any {
    if (obj === null || obj === undefined) return obj;
    if (typeof obj === 'bigint') return obj.toString();
    if (Array.isArray(obj))
      return obj.map((item) => this.serializeBigInt(item));
    if (typeof obj === 'object') {
      const serialized: any = {};
      for (const key in obj) {
        if (obj.hasOwnProperty(key)) {
          serialized[key] = this.serializeBigInt(obj[key]);
        }
      }
      return serialized;
    }
    return obj;
  }

  async deployCoreContracts() {
    await this._ensureInitialized();
    const threshold = 3;

    const eoaBalance = await this.serverWallet.publicClient.getBalance({
      address: this.serverWallet.eoaAccount.address,
    });

    this.logger.log(`EOA Balance: ${eoaBalance}`);

    if (eoaBalance === 0n) {
      return { error: 'Insufficient EOA balance' };
    }

    // Desempaquetar array anidado [[wallets]] -> [wallets]
    const wallets = this.signers[0];

    // Preparar array de smart accounts para los contratos
    const _smartAccounts: `0x${string}`[] = [];
    for (let i = 0; i < wallets.length; i++) {
      _smartAccounts.push(wallets[i]?.wallet as `0x${string}`);
    }

    // ═════════════════════════════════════════════════════════════════════════
    // PASO 1: Verificar si DeployFactory está desplegado
    // ═════════════════════════════════════════════════════════════════════════

    let deployFactoryAddress: `0x${string}`;

    // Si ya tenemos el address en memoria, usarlo
    if (this.deployContractAddress) {
      deployFactoryAddress = this.deployContractAddress
        .contractAddress as `0x${string}`;
      this.logger.log(`✅ Using cached DeployFactory: ${deployFactoryAddress}`);
    } else {
      // Deployar DeployFactory
      this.logger.log('📦 Deploying DeployFactory...');

      try {
        const walletClient: WalletClient = this.serverWallet.walletClient;

        const signerAddresses: `0x${string}`[] = [];
        for (let i = 0; i < wallets.length; i++) {
          signerAddresses.push(wallets[i]?.wallet as `0x${string}`);
        }

        // 1. Deploy Groth16Verifier
        let verifierAddress: `0x${string}`;
        if (this.verifierContractAddress) {
          verifierAddress = this.verifierContractAddress.contractAddress as `0x${string}`;
        } else {
          this.logger.log('📦 Deploying Groth16Verifier...');
          const verifierArtifact = await this.artifactsService.getArtifactByName('Groth16Verifier');
          const verifierHash = await walletClient.deployContract({
            abi: verifierArtifact.abi,
            bytecode: verifierArtifact.bytecode as `0x${string}`,
            account: this.serverWallet.eoaAccount,
            chain: baseSepolia,
          });
          this.verifierContractAddress = await this.serverWallet.publicClient.waitForTransactionReceipt({ hash: verifierHash });
          verifierAddress = this.verifierContractAddress.contractAddress as `0x${string}`;
          this.logger.log(`✅ Groth16Verifier deployed: ${verifierAddress}`);
        }

        // 2. Deploy DeployFactory
        const hash = await walletClient.deployContract({
          abi: this.deployArtifact.abi,
          bytecode: this.deployArtifact.bytecode as `0x${string}`,
          account: this.serverWallet.eoaAccount,
          chain: baseSepolia,
          args: [signerAddresses, threshold, verifierAddress],
        });

        this.deployContractAddress =
          await this.serverWallet.publicClient.waitForTransactionReceipt({
            hash,
          });

        deployFactoryAddress = this.deployContractAddress
          .contractAddress as `0x${string}`;
        this.logger.log(`✅ DeployFactory deployed: ${deployFactoryAddress}`);
      } catch (error) {
        throw new Error('Error deploying DeployFactory contract', {
          cause: error,
        });
      }
    }

    // ═════════════════════════════════════════════════════════════════════════
    // PASO 2: Verificar estado de despliegue de contratos core
    // ═════════════════════════════════════════════════════════════════════════

    // Calcular addresses con CREATE2
    const guardianArtifact = this.artifactList.find(
      (a) => a.name === 'GuardianCouncil',
    );
    if (!guardianArtifact) {
      throw new Error('GuardianCouncil artifact not found');
    }

    const rolesArtifact = this.artifactList.find(
      (a) => a.name === 'RolesContract',
    );
    if (!rolesArtifact) {
      throw new Error('RolesContract artifact not found');
    }

    // Obtener verifierAddress desde DeployFactory
    const verifierAddress = await this.serverWallet.publicClient.readContract({
      address: deployFactoryAddress,
      abi: this.deployArtifact.abi,
      functionName: 'zkVerifier',
    }) as `0x${string}`;

    const guardianCouncilContract = this.deployService.encodeContract({
      artifact: guardianArtifact.artifact as Artifact,
      args: [_smartAccounts, threshold, verifierAddress],
      nameContract: 'GuardianCouncil',
      deployFactoryAddress,
    });

    const rolesContractContract = this.deployService.encodeContract({
      artifact: rolesArtifact.artifact as Artifact,
      args: [_smartAccounts, threshold, guardianCouncilContract.address],
      nameContract: 'RolesContract',
      deployFactoryAddress,
    });

    // Verificar si los contratos ya están desplegados
    const guardianCouncilCode =
      await this.serverWallet.publicClient.getBytecode({
        address: guardianCouncilContract.address as `0x${string}`,
      });

    const rolesContractCode = await this.serverWallet.publicClient.getBytecode({
      address: rolesContractContract.address as `0x${string}`,
    });

    const guardianDeployed =
      guardianCouncilCode && guardianCouncilCode !== '0x';
    const rolesDeployed = rolesContractCode && rolesContractCode !== '0x';

    this.logger.log(
      `GuardianCouncil deployed: ${guardianDeployed ? '✅' : '❌'} (${guardianCouncilContract.address})`,
    );
    this.logger.log(
      `RolesContract deployed: ${rolesDeployed ? '✅' : '❌'} (${rolesContractContract.address})`,
    );

    // ═════════════════════════════════════════════════════════════════════════
    // PASO 3: Retornar el siguiente contrato a desplegar
    // ═════════════════════════════════════════════════════════════════════════

    if (!guardianDeployed) {
      // Desplegar GuardianCouncil primero
      this.logger.log('🔄 Preparing GuardianCouncil deployment...');
      const calls = [
        {
          to: deployFactoryAddress,
          abi: this.deployArtifact.abi,
          functionName: 'deploy',
          args: [
            guardianCouncilContract.bytecode,
            guardianCouncilContract.salt,
          ],
        },
      ];

      return this.serializeBigInt({
        status: 'pending',
        nextContract: 'GuardianCouncil',
        address: guardianCouncilContract.address,
        calls,
      });
    }

    if (!rolesDeployed) {
      // Desplegar RolesContract segundo
      this.logger.log('🔄 Preparing RolesContract deployment...');
      const calls = [
        {
          to: deployFactoryAddress,
          abi: this.deployArtifact.abi,
          functionName: 'deploy',
          args: [rolesContractContract.bytecode, rolesContractContract.salt],
        },
      ];

      return this.serializeBigInt({
        status: 'pending',
        nextContract: 'RolesContract',
        address: rolesContractContract.address,
        calls,
      });
    }

    // Todos los contratos ya están desplegados
    this.logger.log('✅ All core contracts deployed!');
    return this.serializeBigInt({
      status: 'completed',
      contracts: {
        DeployFactory: deployFactoryAddress,
        GuardianCouncil: guardianCouncilContract.address,
        RolesContract: rolesContractContract.address,
      },
    });
  }
}
