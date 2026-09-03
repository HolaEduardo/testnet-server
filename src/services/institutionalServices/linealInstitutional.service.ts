import { Injectable, Logger } from '@nestjs/common';
import ArtifactsService from '../artifactServices/artifacts.service';
import { ConnectedWallet } from '../../interfaces/wallet.interface';
import OperationSenderService from '../signingServices/operationSender.service';
import {WalletService} from "../walletServices/wallet.service";

@Injectable()
export class LinealInstitutionalService {
  private readonly logger = new Logger(LinealInstitutionalService.name);
  private serverWallet: ConnectedWallet;
  private isInitialized = false;

  constructor(
    private readonly artifactsService: ArtifactsService,
    private readonly operationSenderService: OperationSenderService,
    private readonly walletService: WalletService
  ) { }

  private async _ensureInitialized() {
    if (this.isInitialized) return;
    await this.walletService.initializeWeb3Auth();
    this.isInitialized = true;
  }
  /**
   * Vincula un contrato de identidad a la institución
   */
  async linkIdentity(institutionAddress: string, identityAddress: string, wallet: ConnectedWallet | undefined) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('LinealInstitution');

    const calls = [{
      to: institutionAddress as `0x${string}`,
      abi: artifact.abi,
      functionName: 'linkIdentity',
      args: [identityAddress as `0x${string}`],
      value: 0n,
    }];

    return await this.operationSenderService.executeFromService(wallet, calls, 'linkIdentity');
  }

  async issueIdentity(institutionAddress: string, username: string, imageURI: string, wallet: ConnectedWallet | undefined) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('LinealInstitution');

    const calls = [{
      to: institutionAddress as `0x${string}`,
      abi: artifact.abi,
      functionName: 'issueIdentity',
      args: [username, imageURI],
      value: 0n,
    }];

    return await this.operationSenderService.executeFromService(wallet, calls, 'issueIdentity');
  }

  /**
   * Crea una subcuenta dentro de la institución
   */
  async createSubAccount(institutionAddress: string, accountName: string, wallet: ConnectedWallet | undefined) {
    const artifact = await this.artifactsService.getArtifactByName('LinealInstitution');

    const calls = [{
      to: institutionAddress as `0x${string}`,
      abi: artifact.abi,
      functionName: 'createSubAccount',
      args: [accountName],
      value: 0n,
    }];

    return await this.operationSenderService.executeFromService(wallet, calls, 'createSubAccount');
  }

  /**
   * Mueve fondos a una subcuenta dentro de la institución
   */
  async moveFundsToSubAccount(
    institutionAddress: string,
    fromAccount: string,
    toAccount: string,
    tokenAddress: string,
    amount: string,
    wallet: ConnectedWallet | undefined
  ) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('LinealInstitution');

    const calls = [{
      to: institutionAddress as `0x${string}`,
      abi: artifact.abi,
      functionName: 'moveFundsToSubAccount',
      args: [
        fromAccount as `0x${string}`,
        toAccount as `0x${string}`,
        tokenAddress as `0x${string}`,
        BigInt(amount),
      ],
      value: 0n,
    }];

    return await this.operationSenderService.executeFromService(wallet, calls, 'moveFundsToSubAccount');
  }

  /**
   * Obtiene todas las subcuentas creadas por la institución
   */
  async getSubAccounts(wallet: any, institutionAddress: string) {
    await this._ensureInitialized();
    const artifact = await this.artifactsService.getArtifactByName('LinealInstitution');

    try {
      const subAccounts = await wallet.publicClient.readContract({
        address: institutionAddress as `0x${string}`,
        abi: artifact.abi,
        functionName: 'getSubAccounts',
      });

      return subAccounts as string[];
    } catch (error) {
      this.logger.error(`Error getting subAccounts for institution ${institutionAddress}: ${error.message}`);
      throw error;
    }
  }

  async getInstitutionInfo(wallet: any, institutionAddress: string) {
    const artifact = await this.artifactsService.getArtifactByName('LinealInstitution');
    const institutionBank = await wallet.publicClient.readContract({
      address: institutionAddress as `0x${string}`,
      abi: artifact.abi,
      functionName: 'institutionBank',
    });
  }
}
