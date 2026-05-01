import { Injectable, Logger } from '@nestjs/common';
import {type Hex, WalletClient} from 'viem';
import { ConnectedWallet } from '../../interfaces/wallet.interface';

import * as LinealDeployerArtifact from '../../../artifacts/contracts/core/LinealDeployer.sol/LinealDeployer.json';

@Injectable()
export class DeploymentService {
    private readonly logger = new Logger(DeploymentService.name);
    async deploySeedInfrastructure(serverWallet: ConnectedWallet, machines: string[], institutions: string[], operators: string[]) {
        // ── Guards de entrada ──────────────────────────────────────
        this.logger.log('Desplegando infraestructura génesis...');
        const publicClient = serverWallet.publicClient;
        const chain = (await import('viem/chains')).baseSepolia;

        // ── 1. Deploy GenesisVerifier ──────────────────────────────
        this.logger.log('[1/2] Deployando LinealDeployer...');

        const factoryHash = await serverWallet.walletClient.deployContract({
            abi: LinealDeployerArtifact.abi,
            bytecode: LinealDeployerArtifact.bytecode as Hex,
            account: serverWallet.eoaAccount,
            chain,
            args: [
                machines,
                3,                                          // requiredSignatures — 3-of-N
                institutions,
                3,
                operators,
                3,
                3,
                machines
            ],
        });

        const factoryReceipt = await publicClient.waitForTransactionReceipt({
            hash: factoryHash,
        });

        if (!factoryReceipt.contractAddress) {
            throw new Error('LinealDeployer deploy falló — sin contractAddress');
        }

        this.logger.log(`LinealDeployer: ${factoryReceipt.contractAddress}`);
        this.logger.log(`   tx: ${factoryHash}`);

        // ── Resultado ──────────────────────────────────────────────
        const result = {
            status: 'seed_deployed',
            chain: chain.name,
            chainId: chain.id,
            factoryAddress: factoryReceipt.contractAddress,
            factoryTx: factoryHash,
            machines: machines,
            institutions: institutions,
            operators: operators,
            requiredSignatures: 3,
            deployedAt: new Date().toISOString(),
        };

        this.logger.log('Infraestructura génesis desplegada:');
        this.logger.log(JSON.stringify(result, null, 2));

        return result;
    }
}