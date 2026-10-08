import { Injectable, Logger } from '@nestjs/common';
import { type Hex, encodeDeployData, encodeFunctionData } from 'viem';
import { ConnectedEoaWallet, ConnectedWallet } from '../../interfaces/wallet.interface';
import ArtifactsService from '../artifactServices/artifacts.service';
import { OperationService } from '../signingServices/operation.service';

/**
 * DeployContractService
 * ─────────────────────
 * Encapsula DOS estrategias de despliegue:
 *
 * 1. deployWithEoa()
 *    Despliega un contrato directamente desde la EOA del servidor.
 *    Útil para contratos "admin" (ej. LinealDeployer, LinealGenesis).
 *
 * 2. deployThroughLinealDeployer()
 *    Usa la SmartAccount del usuario para llamar al contrato LinealDeployer
 *    (que implementa LinealQorum / multifirma).
 *    El bytecode del contrato destino (ej. LinealInstitution) se codifica
 *    junto con sus args y se pasa al método `deploy(bytes, bytes32)`.
 *    Requiere quórum de servidores firmantes.
 */
@Injectable()
export class DeployContractService {
    private readonly logger = new Logger(DeployContractService.name);

    constructor(
        private readonly artifactsService: ArtifactsService,
        private readonly operationService: OperationService,
    ) {}

    /**
     * Despliegue directo vía EOA (sin multifirma).
     * @param wallet  Wallet EOA del servidor.
     * @param contractName  Nombre del artefacto a desplegar.
     * @param args    Argumentos del constructor del contrato.
     */
    async deployWithEoa(
        wallet: ConnectedEoaWallet,
        contractName: string,
        args: any[],
    ) {
        this.logger.log(`[EOA Deploy] Desplegando ${contractName}...`);
        const artifact = await this.artifactsService.getArtifactByName(contractName);

        const txHash = await wallet.walletClient.deployContract({
            abi: artifact.abi,
            bytecode: artifact.bytecode as Hex,
            account: wallet.eoaAccount,
            chain: wallet.chain,
            args,
        });

        const receipt = await wallet.publicClient.waitForTransactionReceipt({ hash: txHash });
        this.logger.log(`[EOA Deploy] ${contractName} → ${receipt.contractAddress}`);

        return {
            contractName,
            contractAddress: receipt.contractAddress,
            txHash,
            deployer: wallet.eoaAddress,
            chain: wallet.chain.name,
            chainId: wallet.chain.id,
            deployedAt: new Date().toISOString(),
        };
    }

    /**
     * Despliegue a través del contrato LinealDeployer (multifirma SmartAccount).
     *
     * Pasos:
     *  1. Codifica el bytecode + args del contrato destino en un `deployData`.
     *  2. Genera un salt determinístico a partir del nombre + timestamp.
     *  3. Llama a `LinealDeployer.deploy(bytes bytecode, bytes32 salt)` mediante
     *     la SmartAccount usando el bundler (ERC-4337).
     *
     * @param wallet            Wallet conectada con SmartAccount + bundler.
     * @param linealDeployerAddress  Dirección del contrato LinealDeployer ya desplegado.
     * @param targetContractName     Nombre del artefacto a desplegar (ej. "LinealInstitution").
     * @param targetArgs             Argumentos del constructor del contrato destino.
     * @param saltSeed               Semilla para el salt CREATE2 (ej. nombre de la institución).
     */
    async deployThroughLinealDeployer(
        wallet: ConnectedWallet,
        linealDeployerAddress: Hex,
        targetContractName: string,
        targetArgs: any[],
        saltSeed: string = '',
    ): Promise<any> {
        this.logger.log(`[LinealDeployer] Preparando deploy de ${targetContractName} via SmartAccount...`);

        // 1. Cargar artefacto del contrato destino
        const artifact = await this.artifactsService.getArtifactByName(targetContractName);

        // 2. Codificar bytecode + constructor args
        const deployData = encodeDeployData({
            abi: artifact.abi,
            bytecode: artifact.bytecode as Hex,
            args: targetArgs,
        });

        // 3. Generar salt CREATE2 determinístico
        const saltInput = `${targetContractName}:${saltSeed}:${Date.now()}`;
        const salt = ('0x' + Buffer.from(saltInput).toString('hex').padEnd(64, '0').slice(0, 64)) as Hex;

        this.logger.log(`[LinealDeployer] Salt: ${salt}`);

        // 4. Cargar ABI del LinealDeployer
        const deployerArtifact = await this.artifactsService.getArtifactByName('LinealDeployer');

        // 5. Codificar la llamada a LinealDeployer.deploy(bytes, bytes32)
        const callData = encodeFunctionData({
            abi: deployerArtifact.abi,
            functionName: 'deploy',
            args: [deployData, salt],
        });

        // 6. Enviar la operación a través del bundler (SmartAccount ERC-4337)
        const calls = [
            {
                to: linealDeployerAddress,
                data: callData,
                value: 0n,
            },
        ];

        this.logger.log(`[LinealDeployer] Enviando UserOperation a ${linealDeployerAddress}...`);
        const opResult = await this.operationService.sendOperations(wallet, calls);

        this.logger.log(`[LinealDeployer] UserOperation enviada. Hash: ${opResult}`);

        return {
            contractName: targetContractName,
            linealDeployerAddress,
            salt,
            userOpHash: opResult,
            smartAccountAddress: wallet.smartAccountAddress,
            deployedAt: new Date().toISOString(),
            status: 'pending_confirmation',
            note: 'El contrato se desplegará cuando el quórum de servidores confirme la operación en LinealDeployer.',
        };
    }
}
