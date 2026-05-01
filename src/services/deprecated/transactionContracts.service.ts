import {WalletService} from '../walletServices/wallet.service';
import { Artifact } from '../../interfaces/artifacts.interface';
import { ConnectedWallet } from '../../interfaces/wallet.interface';
import { CreateNetworkTransferDto } from '../../interfaces/networkTransfer.interface';
import { Injectable, Logger } from '@nestjs/common';
import ArtifactsService from '../artifactServices/artifacts.service';
import DeployService from '../deployService/deploy.service';
import OperationSenderService from '../signingServices/operationSender.service';
import { coreContracts } from '../../../quorum-sdk/src/typescipt';
import { encodeFunctionData, encodePacked, keccak256 } from 'viem';

@Injectable()
export class TransactionContractsService {
  private readonly logger = new Logger(TransactionContractsService.name);
  private deployFactoryArtifact: Artifact;
  private serverWallet: ConnectedWallet;
  private signers: any[];
  private isInitialized = false;

  constructor(
    private readonly walletService: WalletService,
    private readonly artifactsService: ArtifactsService,
    private readonly deployService: DeployService,
    private readonly operationSenderService: OperationSenderService,
  ) {}

  private async _ensureInitialized() {
    if (this.isInitialized) return;
    this.logger.log('Initializing TransactionContractsService...');
    this.deployFactoryArtifact =
      await this.artifactsService.getArtifactByName('DeployFactory');
    this.isInitialized = true;
    this.logger.log('TransactionContractsService initialized successfully');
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

  async deployTransactionContracts(wallet: ConnectedWallet | any) {
    const threshold = 3;

    // Desempaquetar array anidado [[wallets]] -> [wallets]
    const wallets = this.signers[0];

    // Preparar array de smart accounts para los contratos
    const _smartAccounts: `0x${string}`[] = [];
    for (let i = 0; i < wallets.length; i++) {
      _smartAccounts.push(wallets[i]?.wallet as `0x${string}`);
    }

    // ═════════════════════════════════════════════════════════════════════════
    // PASO 1: Obtener addresses de contratos core desde config
    // ═════════════════════════════════════════════════════════════════════════

    const deployFactoryAddress = coreContracts.DeployFactory as `0x${string}`;
    const guardianCouncilAddress =
      coreContracts.GuardianCouncil as `0x${string}`;
    const rolesContractAddress = coreContracts.RolesContract as `0x${string}`;

    this.logger.log(`📍 Using DeployFactory: ${deployFactoryAddress}`);
    this.logger.log(`📍 Using GuardianCouncil: ${guardianCouncilAddress}`);
    this.logger.log(`📍 Using RolesContract: ${rolesContractAddress}`);

    // Verificar que los contratos core existen
    const deployFactoryCode = await this.serverWallet.publicClient.getBytecode({
      address: deployFactoryAddress,
    });

    if (!deployFactoryCode || deployFactoryCode === '0x') {
      return {
        error: 'DeployFactory not found on blockchain',
        message: 'Deploy core contracts first',
      };
    }

    // ═════════════════════════════════════════════════════════════════════════
    // PASO 2: Calcular addresses de contratos de transacciones con CREATE2
    // ═════════════════════════════════════════════════════════════════════════

    // NetWorkTransferContract
    const networkTransferArtifact =
      await this.artifactsService.getArtifactByName('NetWorkTransferContract');
    const networkTransferContract = this.deployService.encodeContract({
      artifact: networkTransferArtifact,
      args: [
        _smartAccounts,
        threshold,
        guardianCouncilAddress,
        rolesContractAddress,
      ],
      nameContract: 'NetWorkTransferContract',
      deployFactoryAddress,
    });

    // AdministrativeAuthorizationTransferContract
    // Constructor: (_signers, _required, _guardian, _rolesContract)
    // Usa MultiSigBase heredado con todos los signers estáticos
    const adminAuthTransferArtifact =
      await this.artifactsService.getArtifactByName(
        'AdministrativeAuthorizationTransferContract',
      );
    const adminAuthTransferContract = this.deployService.encodeContract({
      artifact: adminAuthTransferArtifact,
      args: [
        _smartAccounts, // Todos los signers estáticos (institucionales + quorum)
        threshold, // Threshold para MultiSig estático
        guardianCouncilAddress, // Guardian
        rolesContractAddress, // RolesContract
      ],
      nameContract: 'AdministrativeAuthorizationTransferContract',
      deployFactoryAddress,
    });

    // Verificar si los contratos ya están desplegados
    const networkTransferCode =
      await this.serverWallet.publicClient.getBytecode({
        address: networkTransferContract.address as `0x${string}`,
      });

    const adminAuthTransferCode =
      await this.serverWallet.publicClient.getBytecode({
        address: adminAuthTransferContract.address as `0x${string}`,
      });

    const networkTransferDeployed =
      networkTransferCode && networkTransferCode !== '0x';
    const adminAuthTransferDeployed =
      adminAuthTransferCode && adminAuthTransferCode !== '0x';

    this.logger.log(
      `NetWorkTransferContract deployed: ${networkTransferDeployed ? '✅' : '❌'} (${networkTransferContract.address})`,
    );
    this.logger.log(
      `AdministrativeAuthorizationTransferContract deployed: ${adminAuthTransferDeployed ? '✅' : '❌'} (${adminAuthTransferContract.address})`,
    );

    // ═════════════════════════════════════════════════════════════════════════
    // PASO 3: Retornar el siguiente contrato a desplegar (con SmartWallet)
    // ═════════════════════════════════════════════════════════════════════════

    if (!networkTransferDeployed) {
      // Desplegar NetWorkTransferContract primero
      this.logger.log('🔄 Preparing NetWorkTransferContract deployment...');
      const calls = [
        {
          to: deployFactoryAddress,
          abi: this.deployFactoryArtifact.abi,
          functionName: 'deploy',
          args: [
            networkTransferContract.bytecode,
            networkTransferContract.salt,
          ],
        },
      ];

      return this.serializeBigInt({
        status: 'pending',
        nextContract: 'NetWorkTransferContract',
        address: networkTransferContract.address,
        calls,
      });
    }

    if (!adminAuthTransferDeployed) {
      // Desplegar AdministrativeAuthorizationTransferContract segundo
      this.logger.log(
        '🔄 Preparing AdministrativeAuthorizationTransferContract deployment...',
      );
      const calls = [
        {
          to: deployFactoryAddress,
          abi: this.deployFactoryArtifact.abi,
          functionName: 'deploy',
          args: [
            adminAuthTransferContract.bytecode,
            adminAuthTransferContract.salt,
          ],
        },
      ];

      return this.serializeBigInt({
        status: 'pending',
        nextContract: 'AdministrativeAuthorizationTransferContract',
        address: adminAuthTransferContract.address,
        calls,
      });
    }

    // Todos los contratos de transacciones ya están desplegados
    this.logger.log('✅ All transaction contracts deployed!');
    return this.serializeBigInt({
      status: 'completed',
      contracts: {
        DeployFactory: deployFactoryAddress,
        GuardianCouncil: guardianCouncilAddress,
        RolesContract: rolesContractAddress,
        NetWorkTransferContract: networkTransferContract.address,
        AdministrativeAuthorizationTransferContract:
          adminAuthTransferContract.address,
      },
    });
  }

  /**
   * Ejecuta el deploy automáticamente sin necesidad de enviar calls manualmente
   * Usa operationSenderService para ejecutar directamente
   */
  async deployAndExecute(wallet: ConnectedWallet | any): Promise<any> {
    await this._ensureInitialized();
    // Obtener el estado actual
    const deployInfo: any = await this.deployTransactionContracts(wallet);

    // Si ya está completed, retornar
    if (deployInfo.status === 'completed') {
      return deployInfo;
    }

    // Si hay un contrato pendiente, ejecutar el deploy
    if (deployInfo.status === 'pending' && deployInfo.calls) {
      this.logger.log(`🚀 Auto-deploying ${deployInfo.nextContract}...`);

      try {
        const result = await this.operationSenderService.executeFromService(
            undefined,
          deployInfo.calls,
          `Deploy ${deployInfo.nextContract}`,
        );

        this.logger.log(`✅ ${deployInfo.nextContract} deployed successfully!`);
        this.logger.log(`   UserOp: ${result.userOperationHash}`);
        this.logger.log(`   Tx: ${result.transactionHash}`);

        return this.serializeBigInt({
          status: 'executed',
          contract: deployInfo.nextContract,
          address: deployInfo.address,
          userOperationHash: result.userOperationHash,
          transactionHash: result.transactionHash,
          message: `${deployInfo.nextContract} deployed. Call this endpoint again to deploy the next contract.`,
        });
      } catch (error) {
        this.logger.error(`❌ Error deploying ${deployInfo.nextContract}:`);
        this.logger.error(error);
        throw error;
      }
    }

    return deployInfo;
  }

  /**
   * Crea la transacción logTransfer con los datos del usuario y la ejecuta con la wallet del servidor (signer).
   * NetWorkTransferContract exige onlySigner y validación post-cuántica: el signer debe tener registrado
   * un commitment = keccak256(secret). Se llama setQuantumCommitment antes de logTransfer en la misma UserOp.
   */
  async createUserNetWorkTransaction(dto: CreateNetworkTransferDto) {
    const networkTransferArtifact =
      await this.artifactsService.getArtifactByName('NetWorkTransferContract');
    const contractAddress =
      coreContracts.NetWorkTransferContract as `0x${string}`;

    const amount =
      typeof dto.body.amount === 'string'
        ? BigInt(dto.body.amount)
        : dto.body.amount;

    // Commitment = keccak256(abi.encodePacked(secret)), como en el contrato
    const commitmentHash = keccak256(
      encodePacked(['string'], [dto.body.secret]),
    );

    const dataSetCommitment = encodeFunctionData({
      abi: networkTransferArtifact.abi,
      functionName: 'setQuantumCommitment',
      args: [commitmentHash],
    });

    const dataLogTransfer = encodeFunctionData({
      abi: networkTransferArtifact.abi,
      functionName: 'logTransfer',
      args: [
        dto.body.to,
        amount,
        dto.body.referenceHash,
        dto.body.secret,
      ],
    });

    const calls = [
      { to: contractAddress, data: dataSetCommitment, value: 0n },
      { to: contractAddress, data: dataLogTransfer, value: 0n },
    ];

    const receipt =
      await this.operationSenderService.sendServerOperations(calls, undefined);

    return this.serializeBigInt({
      userOperationHash: receipt.userOpHash,
      transactionHash: receipt.receipt.transactionHash,
    });
  }
}
