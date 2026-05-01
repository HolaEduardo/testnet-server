import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { Artifact } from '../../interfaces/artifacts.interface';
import * as fs from 'fs/promises';
import * as path from 'path';

/**
 * @service ReputationArtifactsService
 * @notice Servicio de artifacts dedicado exclusivamente al contrato ReputationNFT.
 * Está separado del ArtifactsService principal para no afectar el despliegue
 * del stack core cuando ReputationNFT aún no está compilado.
 */
@Injectable()
export class ReputationArtifactsService implements OnModuleInit {
  private readonly logger = new Logger(ReputationArtifactsService.name);

  private readonly ARTIFACTS_PATH = path.join(
    process.cwd(),
    'artifacts',
    'contracts',
    'products',
    'ReputationNFT.sol',
  );

  private artifact: Artifact | null = null;
  private loaded = false;

  async onModuleInit() {
    try {
      await this._load();
    } catch (error) {
      // No lanzamos error: el contrato puede no estar compilado todavía.
      this.logger.warn(
        `⚠️  ReputationNFT artifact not found — run 'npx hardhat compile' when ready. (${error.message})`,
      );
    }
  }

  private async _load() {
    const artifactPath = path.join(this.ARTIFACTS_PATH, 'ReputationNFT.json');
    const fileContent = await fs.readFile(artifactPath, 'utf-8');
    const parsed = JSON.parse(fileContent);

    this.artifact = {
      abi: parsed.abi,
      bytecode: parsed.bytecode,
      contractName: parsed.contractName || 'ReputationNFT',
    };

    this.loaded = true;
    this.logger.log('✅ ReputationNFT artifact loaded.');
  }

  /**
   * @notice Retorna el artifact compilado del ReputationNFT.
   * Lanza un error si no está compilado todavía.
   */
  public getArtifact(): Artifact {
    if (!this.artifact) {
      throw new Error(
        'ReputationNFT artifact not loaded. Run "npx hardhat compile" first.',
      );
    }
    return this.artifact;
  }

  public isReady(): boolean {
    return this.loaded;
  }
}
