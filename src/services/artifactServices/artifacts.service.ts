import { ArtifactList, Artifact } from '../../interfaces/artifacts.interface';
import { Injectable, OnModuleInit, Logger } from '@nestjs/common';
import * as fs from 'fs/promises';
import * as path from 'path';

// Mapping de contratos a sus carpetas
const CONTRACT_FOLDERS: Record<string, string> = {
  LinealDeployer: 'core',
  LinealBank: 'economy/banks',
  LinealTransaction: 'economy/banks',
  LinealRouter: 'economy/paymasters',
  LinealPaymaster: 'economy/paymasters',
  LinealLiquidity: 'economy/Liquidity',
  LinealDex: 'economy/Liquidity',
  LinealMilestones: 'economy/Liquidity',
  LinealPreSeed: 'economy/Liquidity',
  LinealAccountFactory: 'economy/accounts',
  LinealAccount: 'economy/accounts',
  LinealCitizens: 'institution',
  LinealReputation: 'institution',
  LinealTender: 'institution',
  LinealGenesis: 'kernel',
  LinealInstitution: 'institution',
  LinealToken: 'economy/token',
  LinealEconomy: 'kernel',
  EntryPoint: 'core'
};

@Injectable()
class ArtifactsService implements OnModuleInit {
  private readonly logger = new Logger(ArtifactsService.name);
  private artifacts: ArtifactList[] = [];
  private artifactList: ArtifactList[] = [];
  private readonly ARTIFACTS_PATH = path.join(
    process.cwd(),
    'artifacts',
    'contracts',
  );

  async onModuleInit() {
    await this._init();
  }

  private async _init() {
    for (let i = 0; i < this.artifactList.length; i++) {
      try {
        await this._addArtifactToList(this.artifactList[i].name);
      } catch (error) {
        this.logger.warn(
          `Could not load artifact ${this.artifactList[i].name}: ${(error as Error).message}`,
        );
      }
    }
    this.logger.log(`Loaded ${this.artifacts.length} artifacts`);
  }

  private async _addArtifactToList(nameContract: string) {
    this.artifacts.push({
      name: nameContract,
      artifact: await this.getArtifactByName(nameContract),
      args: null,
    });
  }

  public getAllArtifacts(): ArtifactList[] {
    return this.artifacts;
  }

  public async getArtifactByName(contractName: string): Promise<Artifact> {
    // Obtener la carpeta del contrato desde el mapping
    const folder = CONTRACT_FOLDERS[contractName];

    if (!folder) {
      throw new Error(`Unknown contract folder for: ${contractName}`);
    }

    // Path: artifacts/contracts/{folder}/{ContractName}.sol/{ContractName}.json
    const artifactPath = path.join(
      this.ARTIFACTS_PATH,
      folder,
      `${contractName}.sol`,
      `${contractName}.json`,
    );

    try {
      const fileContent = await fs.readFile(artifactPath, 'utf-8');
      const artifact = JSON.parse(fileContent);

      return {
        abi: artifact.abi,
        bytecode: artifact.bytecode,
        contractName: artifact.contractName || contractName,
      };
    } catch (error) {
      throw new Error(
        `Failed to load artifact for ${contractName} at ${artifactPath}: ${(error as Error).message}`,
      );
    }
  }
}

export default ArtifactsService;
