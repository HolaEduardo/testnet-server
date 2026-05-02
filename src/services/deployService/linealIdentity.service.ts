import { Injectable, Logger } from '@nestjs/common';
import { type Abi, type Hex } from 'viem';
import ArtifactsService from '../artifactServices/artifacts.service';
import DeployService from './deploy.service';
import { SignerService } from '../signingServices/signer.service';
import { Artifact, ArtifactList } from '../../interfaces/artifacts.interface';
import { ConnectedWallet } from '../../interfaces/wallet.interface';
// NO TOCAR, ES ESTANDAR DE DESARROLLO, USAR COMO GUÍA.

@Injectable()
export class LinealIdentityService {
  private readonly logger = new Logger(LinealIdentityService.name);
  private deployArtifact: Artifact;
  private factoryArtifact: Artifact;
  private identityArtifact: Artifact;
  private isInitialized = false;

  constructor(
    private readonly artifactsService: ArtifactsService,
    private readonly deployService: DeployService,
    private readonly signerService: SignerService,
  ) { }

  private async _ensureInitialized() {
    if (this.isInitialized) return;
    this.logger.log('Initializing LinealIdentityService...');

    this.deployArtifact = await this.artifactsService.getArtifactByName('LinealDeployer');
    this.factoryArtifact = await this.artifactsService.getArtifactByName('LinealIdentityFactory');
    this.identityArtifact = await this.artifactsService.getArtifactByName('LinealIdentity');
    this.isInitialized = true;
    this.logger.log('LinealIdentityService initialized successfully');
  }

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

  /**
   * PASO 1: Desplegar LinealIdentityFactory usando el LinealDeployer
   * PASO 2: Desplegar LinealIdentity usando la Factory
   * El linealDeployerAddress ya está desplegado y se recibe como argumento.
   */
  async deployLinealIdentity(
    wallet: ConnectedWallet,
    machines: `0x${string}`[],
    institutions: `0x${string}`[],
    operators: `0x${string}`[],
    requiredSignatures: number,
    linealDeployerAddress: `0x${string}`,
  ) {
    await this._ensureInitialized();

    const eoaBalance = await wallet.publicClient.getBalance({
      address: wallet.eoaAccount.address,
    });
    if (eoaBalance === 0n) {
      return { error: 'Insufficient EOA balance' };
    }

    // ═══════════════════════════════════════════════════════════════════
    // PASO 1: Desplegar LinealIdentityFactory via LinealDeployer
    // ═══════════════════════════════════════════════════════════════════
    const factoryContract = this.deployService.encodeContract({
      artifact: this.factoryArtifact,
      args: [
        machines, machines.length,
        institutions, institutions.length,
        operators, operators.length,
        requiredSignatures,
      ],
      nameContract: 'LinealIdentityFactory',
      deployFactoryAddress: linealDeployerAddress,
    });

    const factoryCode = await wallet.publicClient.getBytecode({
      address: factoryContract.address as `0x${string}`,
    });
    const factoryDeployed = factoryCode && factoryCode !== '0x';
    this.logger.log(`LinealIdentityFactory deployed: ${factoryDeployed ? 'si' : 'no'} (${factoryContract.address})`);

    if (!factoryDeployed) {
      this.logger.log(`Desplegando LinealIdentityFactory via Deployer: ${linealDeployerAddress}`);
      const factoryResult = await this.signerService.executeUserOp(wallet, {
        calls: [{
          to: linealDeployerAddress,
          abi: this.deployArtifact.abi as Abi,
          functionName: 'deploy',
          args: [factoryContract.bytecode, factoryContract.salt],
        }],
        operationName: 'DeployLinealIdentityFactory',
      });
      return this.serializeBigInt({
        status: 'executing',
        contract: 'LinealIdentityFactory',
        address: factoryContract.address,
        userOpHash: factoryResult.userOperationHash,
        transactionHash: factoryResult.transactionHash,
        signers: { machines, institutions, operators },
        requiredSignatures,
      });
    }

    // Factory ya desplegada
    return this.serializeBigInt({
      status: 'completed',
      contract: 'LinealIdentityFactory',
      address: factoryContract.address,
      signers: { machines, institutions, operators },
      requiredSignatures,
    });
  }

  /**
   * Despliega un contrato LinealIdentity llamando a createIdentitySystem en la Factory.
   */
  async createLinealIdentity(
    wallet: ConnectedWallet,
    machines: `0x${string}`[],
    institutions: `0x${string}`[],
    operators: `0x${string}`[],
    requiredSignatures: number,
    factoryAddress: `0x${string}`,
  ) {
    await this._ensureInitialized();

    const identityContract = this.deployService.encodeContract({
      artifact: this.identityArtifact,
      args: [
        machines, machines.length,
        institutions, institutions.length,
        operators, operators.length,
        requiredSignatures,
      ],
      nameContract: 'LinealIdentity',
      deployFactoryAddress: factoryAddress,
    });

    const code = await wallet.publicClient.getBytecode({
      address: identityContract.address as `0x${string}`,
    });
    console.log(code);
    if (code && code !== '0x') {
      return this.serializeBigInt({
        status: 'already_deployed',
        contract: 'LinealIdentity',
        address: identityContract.address,
        factoryAddress,
      });
    }

    this.logger.log(`Desplegando LinealIdentity via Factory: ${factoryAddress}`);
    const result = await this.signerService.executeUserOp(wallet, {
      calls: [{
        to: factoryAddress,
        abi: this.factoryArtifact.abi as Abi,
        functionName: 'createIdentitySystem',
        args: [identityContract.salt, identityContract.bytecode],
      }],
      operationName: 'CreateLinealIdentity',
    });

    return this.serializeBigInt({
      status: 'executing',
      contract: 'LinealIdentity',
      address: identityContract.address,
      factoryAddress,
      userOpHash: result.userOperationHash,
      transactionHash: result.transactionHash,
      signers: { machines, institutions, operators },
      requiredSignatures,
    });
  }
}



