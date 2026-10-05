import { Injectable, Logger } from '@nestjs/common';
import {type Hex} from 'viem';
import { ConnectedEoaWallet, ConnectedWallet } from '../../interfaces/wallet.interface';
import { ethers } from "ethers";
import ArtifactsService from '../artifactServices/artifacts.service';

@Injectable()
export class DeploymentService {
    private readonly logger = new Logger(DeploymentService.name);

    constructor(
      private readonly artifactsService: ArtifactsService,
    ) {
    }

    async deploy(
        wallet: ConnectedEoaWallet,
        contractName: string,
        args: any,
    ) {
        this.logger.log('Desplegando sistema económico...');
        const publicClient = wallet.publicClient;
        const artifact = await this.artifactsService.getArtifactByName(contractName);

        this.logger.log('[1/3] Deployando ', wallet.eoaAccount.address);


        const coinHash = await wallet.walletClient.deployContract({
            abi: artifact.abi,
            bytecode: artifact.bytecode as Hex,
            account: wallet.eoaAccount,
            chain: wallet.chain,
            args: args,
        });
        const coinReceipt = await publicClient.waitForTransactionReceipt({ hash: coinHash });
        this.logger.log(`Contract Address: ${coinReceipt.contractAddress}`);

        const result = {
            chain: wallet.chain.name,
            chainId: wallet.chain.id,
            contractAddress: coinReceipt.contractAddress,
            deployedAt: new Date().toISOString(),
            deployer: wallet.eoaAccount.address
        };

        this.logger.log('Sistema económico desplegado:');
        this.logger.log(JSON.stringify(result, null, 2));

        return result;
    }
}