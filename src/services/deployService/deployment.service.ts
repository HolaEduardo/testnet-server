import { Injectable, Logger } from '@nestjs/common';
import {type Hex, WalletClient} from 'viem';
import { ConnectedWallet } from '../../interfaces/wallet.interface';

import * as LinealDeployerArtifact from '../../../artifacts/contracts/core/LinealDeployer.sol/LinealDeployer.json';
import * as LinealCoinArtifact from '../../../artifacts/contracts/economy/token/LinealCoin.sol/LinealCoin.json';
import * as LinealInstitutionArtifact from '../../../artifacts/contracts/institution/LinealInstitution.sol/LinealInstitution.json';
import * as LinealIdentityArtifact from '../../../artifacts/contracts/identity/LinealIdentity.sol/LinealIdentity.json';

@Injectable()
export class DeploymentService {
    private readonly logger = new Logger(DeploymentService.name);
    async deploySeedInfrastructure(serverWallet: ConnectedWallet, machines: string[], institutions: string[], operators: string[]) {
        // ── Guards de entrada ──────────────────────────────────────
        this.logger.log('Desplegando infraestructura génesis...');
        const publicClient = serverWallet.publicClient;
        const chain = (await import('viem/chains')).baseSepolia;

        // ── 1. Deploy GenesisVerifier ──────────────────────────────
        this.logger.log('[1/2] Deployando LinealDeployer...',  serverWallet.eoaAccount.address);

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

    async deployEconomySystem(
        serverWallet: ConnectedWallet,
        coinName: string,
        coinSymbol: string,
        institutionName: string,
        usdcAddress: string,
        machines: string[],
        institutions: string[],
        operators: string[]
    ) {
        this.logger.log('Desplegando sistema económico...');
        const publicClient = serverWallet.publicClient;
        const chain = (await import('viem/chains')).baseSepolia;

        // 1. Deploy LinealCoin
        this.logger.log('[1/3] Deployando LinealCoin...', serverWallet.eoaAccount.address);
        const coinHash = await serverWallet.walletClient.deployContract({
            abi: LinealCoinArtifact.abi,
            bytecode: LinealCoinArtifact.bytecode as Hex,
            account: serverWallet.eoaAccount,
            chain,
            args: [
                coinName,
                coinSymbol,
                machines,
                3,
                institutions,
                3,
                operators,
                3,
                3
            ],
        });
        const coinReceipt = await publicClient.waitForTransactionReceipt({ hash: coinHash });
        this.logger.log(`LinealCoin: ${coinReceipt.contractAddress}`);

        // 2. Deploy LinealInstitution
        this.logger.log('[2/3] Deployando LinealInstitution...');
        const instHash = await serverWallet.walletClient.deployContract({
            abi: LinealInstitutionArtifact.abi,
            bytecode: LinealInstitutionArtifact.bytecode as Hex,
            account: serverWallet.eoaAccount,
            chain,
            args: [
                institutionName,
                machines,
                3,
                institutions,
                3,
                operators,
                3,
                3,
                usdcAddress
            ],
        });
        const instReceipt = await publicClient.waitForTransactionReceipt({ hash: instHash });
        this.logger.log(`LinealInstitution: ${instReceipt.contractAddress}`);

        // 3. Deploy LinealIdentity
        this.logger.log('[3/3] Deployando LinealIdentity...');
        const idHash = await serverWallet.walletClient.deployContract({
            abi: LinealIdentityArtifact.abi,
            bytecode: LinealIdentityArtifact.bytecode as Hex,
            account: serverWallet.eoaAccount,
            chain,
            args: [
                instReceipt.contractAddress
            ],
        });
        const idReceipt = await publicClient.waitForTransactionReceipt({ hash: idHash });
        this.logger.log(`LinealIdentity: ${idReceipt.contractAddress}`);

        const result = {
            status: 'economy_system_deployed',
            chain: chain.name,
            chainId: chain.id,
            linealCoinAddress: coinReceipt.contractAddress,
            linealInstitutionAddress: instReceipt.contractAddress,
            linealIdentityAddress: idReceipt.contractAddress,
            deployedAt: new Date().toISOString(),
        };

        this.logger.log('Sistema económico desplegado:');
        this.logger.log(JSON.stringify(result, null, 2));

        return result;
    }
}