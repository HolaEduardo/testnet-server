import { Injectable, Logger } from '@nestjs/common';
import {type Hex} from 'viem';
import { ConnectedWallet } from '../../interfaces/wallet.interface';
import { ethers } from "ethers";

import * as LinealGenesisArtifact from '../../../artifacts/contracts/kernel/LinealGenesis.sol/LinealGenesis.json';
import * as LinealTokenArtifact from '../../../artifacts/contracts/economy/token/LinealToken.sol/LinealToken.json';
import * as LinealInstitutionArtifact from '../../../artifacts/contracts/institution/LinealInstitution.sol/LinealInstitution.json';
import * as LinealCitizensArtifact from '../../../artifacts/contracts/identity/LinealCitizens.sol/LinealCitizens.json';

@Injectable()
export class DeploymentService {
    private readonly logger = new Logger(DeploymentService.name);

    constructor(
    ) {
    }
    async deploySeedInfrastructure(serverWallet: ConnectedWallet, machines: string[], institutions: string[], operators: string[]) {
        // ── Guards de entrada ──────────────────────────────────────
        this.logger.log('Desplegando infraestructura génesis...');
        const publicClient = serverWallet.publicClient;
        const chain = (await import('viem/chains')).baseSepolia;

        // ── 1. Deploy GenesisVerifier ──────────────────────────────
        this.logger.log('[1/2] Deployando LinealGenesis...',  serverWallet.eoaAccount.address);

        const factoryHash = await serverWallet.walletClient.deployContract({
            abi: LinealGenesisArtifact.abi,
            bytecode: LinealGenesisArtifact.bytecode as Hex,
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
            throw new Error('LinealGenesis deploy falló — sin contractAddress');
        }

        this.logger.log(`LinealGenesis: ${factoryReceipt.contractAddress}`);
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

    async getBankAddress(contractAddress: string, provider: ethers.Provider): Promise<string> {
        // ABI del contrato LinealInstitution
        const abi = [
            "function institutionBank() public view returns (address)"
        ];

        // Crear una instancia del contrato
        const contract = new ethers.Contract(contractAddress, abi, provider);

        this.logger.log(`Verificando estado de institutionBank en el contrato: ${contractAddress}`);
        try {
            const bankAddress = await contract.institutionBank();
            this.logger.log(`Dirección obtenida de institutionBank: ${bankAddress}`);
            return bankAddress;
        } catch (error) {
            this.logger.error(`Error al obtener institutionBank: ${error.message}`);
            throw new Error('No se pudo obtener la dirección de institutionBank. Verifique el contrato.');
        }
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

        // 1. Deploy LinealToken
        this.logger.log('[1/3] Deployando LinealToken...', serverWallet.eoaAccount.address);
        console.log('[LinealGenesis]', coinName);
        console.log('[LinealGenesis]', institutions);
        console.log('[LinealTokenArtifact]', usdcAddress);
        console.log('[LinealTokenArtifact]', machines);
        console.log('[LinealTokenArtifact]', institutions);
        console.log('[LinealCitizensArtifact]', operators);


        const coinHash = await serverWallet.walletClient.deployContract({
            abi: LinealTokenArtifact.abi,
            bytecode: LinealTokenArtifact.bytecode as Hex,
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
                6
            ],
        });
        const coinReceipt = await publicClient.waitForTransactionReceipt({ hash: coinHash });
        this.logger.log(`LinealToken: ${coinReceipt.contractAddress}`);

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
        const rpcUrl = chain.rpcUrls.default.http[0];
        if (!rpcUrl) {
            throw new Error('No se encontró una URL RPC válida en la configuración de la cadena.');
        }
        const contractAddress = instReceipt.contractAddress;
        if (!contractAddress) {
            throw new Error('No se encontró una dirección de contrato válida para LinealInstitution.');
        }
        const institutionBank = await this.getBankAddress(contractAddress, new ethers.JsonRpcProvider(rpcUrl));
        // 3. Deploy Linea
        // lIdentity
        this.logger.log('[3/3] Deployando LinealCitizens...');
        const idHash = await serverWallet.walletClient.deployContract({
            abi: LinealCitizensArtifact.abi,
            bytecode: LinealCitizensArtifact.bytecode as Hex,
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
            linealQorumBankAddress: institutionBank,
            deployedAt: new Date().toISOString(),
        };

        this.logger.log('Sistema económico desplegado:');
        this.logger.log(JSON.stringify(result, null, 2));

        return result;
    }
}