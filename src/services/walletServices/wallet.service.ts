import { forwardRef, Inject, Injectable, Logger } from '@nestjs/common';
import { createSmartAccountClient } from 'permissionless';
import {
    Chain,
    createPublicClient,
    createWalletClient,
    formatEther,
    http,
    type PublicClient,
} from 'viem';
import {
    createBundlerClient,
    createPaymasterClient,
    toCoinbaseSmartAccount,
} from 'viem/account-abstraction';
import { privateKeyToAccount } from 'viem/accounts';
import { baseSepolia } from 'viem/chains';
import { ConnectedEoaWallet, ConnectedWallet } from '../../interfaces/wallet.interface';
import { OperationService } from '../signingServices/operation.service';
import { machineId } from 'node-machine-id';
import { scrypt, toUtf8Bytes, Wallet } from 'ethers';
import ArtifactsService from '../artifactServices/artifacts.service';
import { toSimpleSmartAccount } from 'permissionless/accounts';
import { createPimlicoClient } from 'permissionless/clients/pimlico';
import { PaymasterService } from './paymaster.service';

const ENTRYPOINT = "0x433709009B8330FDa32311DF1C2AFA402eD8D009" as const;
const RPC_URL = process.env.RPC_URL || "http://host.docker.internal:8545";
const ALTO_URL = process.env.ALTO_URL || "http://host.docker.internal:3030/rpc";
@Injectable()
export class WalletService {
    private readonly logger = new Logger(WalletService.name);

    constructor(
        @Inject(forwardRef(() => OperationService))
        private readonly operationService: OperationService,
        private readonly paymasterService: PaymasterService,
    ) {}

    public async getServerWallet(institutionId: string, bundlerUrl: string | undefined) {
        const id = await machineId();
        return  await this.userConnect(institutionId, id, true, bundlerUrl);
    }

    public async walletFromSecret(secret: string, salt: string): Promise<Wallet> {
        const key = await scrypt(
            toUtf8Bytes(secret.normalize("NFKD")),
            toUtf8Bytes(salt),
            2 ** 17, // N: costo de CPU/memoria
            8,       // r
            1,       // p
            32       // 32 bytes = clave privada
        );
        return new Wallet(key);
    }

    public async userConnect(institutionId: string, token: string, isMe: boolean = false, bundlerUrl: string | undefined
    ): Promise<ConnectedWallet | any> {
        const w = await this.walletFromSecret(token, institutionId);
        const account = privateKeyToAccount(w.privateKey as `0x${string}`);
        const localPublicClient = this._initCreatePublicClient();

        // La smart account se crea primero para poder pasarla al bundler client.
        // viem calcula la dirección (counterfactual) y agrega factory/factoryData
        // solo en la primera UserOperation, si la cuenta aún no está desplegada.
        const smartAccount = await toCoinbaseSmartAccount({
            client: localPublicClient,
            owners: [account],
            version: '1.1',
        });

        const paymasterClient = createPaymasterClient({
            transport: http(bundlerUrl),
        });

        const localBundlerClient = createBundlerClient({
            account: smartAccount,
            client: localPublicClient,
            transport: http(bundlerUrl),
            chain: baseSepolia,
            paymaster: paymasterClient,
        });

        const localWalletClient = createWalletClient({
            account: account,
            chain: baseSepolia,
            transport: http()
        });

        const address = smartAccount.address;

        // isDeployed es una función async: hay que llamarla con await.
        const isCurrentlyDeployed = await smartAccount.isDeployed();

        const balance = await localPublicClient.getBalance({ address });
        const ethBalance = formatEther(balance);

        const connectedWallet: ConnectedWallet = {
            smartAccount: smartAccount,
            publicClient: localPublicClient,
            bundlerClient: localBundlerClient,
            walletClient: localWalletClient,
            eoaAccount: account,
            eoaAddress: account.address,
            smartAccountAddress: address,
            ethBalance: ethBalance
        };

        if (!isCurrentlyDeployed) {
            const allCalls = [
                {
                    to: address,
                    data: '0x' as `0x${string}`,
                    value: 0n,
                },
            ];
            await this.operationService.sendOperations(connectedWallet, allCalls);
            this.logger.log('SmartAccount deployed');
        }
        if (isMe) {
            return {
                soulWallet: account.address,
                smartAccountAddress: address,
            };
        }
        return connectedWallet;
    }

    public async userConnectV2(
        institutionId: string, tokenId: string, isMe: boolean = false,
    ): Promise<any> {

        const w = await this.walletFromSecret(tokenId, institutionId);

        const account = privateKeyToAccount(w.privateKey as `0x${string}`);

        const localChain: Chain = {
            id: 1312,
            name: 'Lineal Qorum',
            nativeCurrency: { name: 'Qorum', symbol: 'QRM', decimals: 18 },
            rpcUrls: {
                default: { http: [RPC_URL] },
            },
        };

        const publicClient = createPublicClient({
            chain: localChain,
            transport: http(RPC_URL),
        }) as PublicClient;

        const pimlicoClient = createPimlicoClient({
            transport: http(ALTO_URL),
            entryPoint: { address: ENTRYPOINT, version: "0.8" },
        });

        const smartAccount = await toSimpleSmartAccount({
            client: publicClient,
            owner: account,
            factoryAddress: "0xAD07bbb7bEA77E323C838481F668d22864e9F66E" as `0x${string}`,
            entryPoint: { address: ENTRYPOINT, version: "0.8" },
        });

        console.log(smartAccount.address);

        const bundlerClient = createSmartAccountClient({
            account: smartAccount,
            client: publicClient,
            bundlerTransport: http(ALTO_URL),
            chain: localChain,
            paymaster: {
                getPaymasterStubData: async (userOperation) => {
                    const res = await this.paymasterService.getStubData(userOperation);
                    return {
                        ...res,
                        paymasterVerificationGasLimit: BigInt(res.paymasterVerificationGasLimit),
                        paymasterPostOpGasLimit: BigInt(res.paymasterPostOpGasLimit),
                    };
                },
                getPaymasterData: async (userOperation) => {
                    const res = await this.paymasterService.getData(userOperation);
                    return {
                        ...res,
                        paymasterVerificationGasLimit: BigInt(res.paymasterVerificationGasLimit),
                        paymasterPostOpGasLimit: BigInt(res.paymasterPostOpGasLimit),
                    };
                },
            },
            userOperation: {
                estimateFeesPerGas: async () => {
                    const r = await pimlicoClient.getUserOperationGasPrice();
                    return r.fast;
                },
            },
        });

        const address = smartAccount.address;

        const code = (await publicClient.getCode({
            address: address,
        })) as `0x${string}`;

        const isCurrentlyDeployed = code && code !== '0x';

        const balance = await publicClient.getBalance({ address });
        const ethBalance = formatEther(balance);

        const connectedWallet: any = {
            smartAccount,
            publicClient,
            bundlerClient,
        };

        if (!isCurrentlyDeployed) {
            const allCalls = [
                {
                    to: smartAccount.address,
                    data: '0x' as `0x${string}`,
                    value: 0n,
                },
            ];
            await this.operationService.sendOperations(connectedWallet, allCalls);
            this.logger.log('SmartAccount deployed');
        }
        if (isMe) {
            return {
                soulWallet: account.address,
                smartAccountAddress: smartAccount.address,
            };
        }
        return connectedWallet;
    }


    private _initCreatePublicClient() {
        return createPublicClient({
            chain: baseSepolia,
            transport: http(),
        }) as PublicClient;
    }

    private _initCreatePublicClientQorum(chain) {
        return createPublicClient({
            chain: chain,
            transport: http("https://rpc.qorum.one"),
        }) as PublicClient;
    }

}