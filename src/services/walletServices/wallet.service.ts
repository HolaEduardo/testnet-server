import { forwardRef, Inject, Injectable, Logger } from '@nestjs/common';
import { Implementation, toMetaMaskSmartAccount } from '@metamask/smart-accounts-kit';
import { createSmartAccountClient } from "permissionless";
import { toSimple7702SmartAccount, toSmartAccount } from 'viem/account-abstraction';
import { createPublicClient, createWalletClient, formatEther, http, keccak256, type PublicClient, toHex } from 'viem';
import { privateKeyToAccount } from 'viem/accounts';
import { createBundlerClient, createPaymasterClient } from 'viem/account-abstraction';
import { baseSepolia } from 'viem/chains';
import { Chain } from 'viem';
import { ConnectedEoaWallet, ConnectedWallet } from '../../interfaces/wallet.interface';
import { OperationService } from '../signingServices/operation.service';
import { machineId } from 'node-machine-id';
import { Wallet, scrypt, toUtf8Bytes } from "ethers";
import ArtifactsService from '../artifactServices/artifacts.service';

@Injectable()
export class WalletService {
    private readonly logger = new Logger(WalletService.name);
    private serverWallet: any = undefined;
    private readonly PIMLICO_API_KEY = 'pim_7Ax7xD2ZgVQ7MKDmtLbiNF';
    private readonly BUNDLER_URL = `https://api.pimlico.io/v2/84532/rpc?apikey=${this.PIMLICO_API_KEY}`;

    constructor(
      @Inject(forwardRef(() => OperationService))
      private readonly operationService: OperationService,
      private readonly artifactsService: ArtifactsService,
    ) {

    }

    public async getServerWallet(isMe = false) {
            const id = await machineId();
            return  await this.userConnect(id, isMe);
    }
    /**
     * Conecta una wallet de usuario usando un token JWT proporcionado externamente.
     */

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

    /**
     * Conecta una wallet de usuario usando un token JWT proporcionado externamente.
     */
    public async userConnectWithEoa(
      tokenId: string, isMe: boolean = false,
    ): Promise<ConnectedEoaWallet | any> {
        let token = tokenId.replace("Bearer ", "").trim().replace(/\s+/g, '');
        const w = await this.walletFromSecret(token, "miapp-v1");

        const account = privateKeyToAccount(w.privateKey as `0x${string}`);

        this.logger.debug(`Connecting to Web3Auth with token length: ${token.length}`);

        const chain: Chain = {
            id: 1312, // OJO: además pusiste id: 1, pero tu chainId real es 1312 según tu genesis.json
            name: 'Lineal Qorum',
            nativeCurrency: { name: 'Qorum', symbol: 'QRM', decimals: 18 },
            rpcUrls: {
                default: {
                    http: ['https://rpc.qorum.one'],
                },
            },
        };

        const walletClient = createWalletClient({
            account: account,
            chain: chain,
            transport: http("https://rpc.qorum.one"),
        });

        const publicClient = this._initCreatePublicClientQorum(chain);

        const balance = await publicClient.getBalance({
            address: account.address
        });

        if (isMe) {
            return {
                eoaAddress: account.address,
                balance: formatEther(balance),
            };
        }

        return {
            publicClient: publicClient,
            walletClient: walletClient,
            eoaAccount: account,
            eoaAddress: account.address,
            chain: chain
        };
    }

    /**
     * Conecta una wallet de usuario usando un token JWT proporcionado externamente.
     */

    public async userConnect(
      tokenId: string, isMe: boolean = false,
    ): Promise<ConnectedWallet | any> {

        let token = tokenId.replace("Bearer ", "").trim().replace(/\s+/g, '');
        const w = await this.walletFromSecret(token, "miapp-v1");

        const account = privateKeyToAccount(w.privateKey as `0x${string}`);
        const localPublicClient = this._initCreatePublicClient();

        const paymasterClient = createPaymasterClient({
            transport: http(this.BUNDLER_URL),
        });

        const localBundlerClient = createBundlerClient({
            client: localPublicClient,
            transport: http(this.BUNDLER_URL),
            chain: baseSepolia,
            paymaster: paymasterClient,
        });
        const localWalletClient = createWalletClient({
            account: account,
            chain: baseSepolia,
            transport: http()
        });

        const salt = keccak256(toHex(account.address));

        const counterfactualSmartAccount = await toMetaMaskSmartAccount({
            client: localPublicClient,
            implementation: Implementation.Hybrid,
            deployParams: [account.address, [], [], []],
            deploySalt: salt,
            signer: { account: account },
        });

        const address = counterfactualSmartAccount.address;

        const code = (await localPublicClient.getCode({
            address: address,
        })) as `0x${string}`;

        const isCurrentlyDeployed = code && code !== '0x';

        let finalSmartAccount;
        if (isCurrentlyDeployed) {
            finalSmartAccount = await toMetaMaskSmartAccount({
                client: localPublicClient,
                implementation: Implementation.Hybrid,
                address: address,
                signer: { account: account },
            });
        } else {
            finalSmartAccount = counterfactualSmartAccount;
        }

        const balance = await localPublicClient.getBalance({ address });
        const ethBalance = formatEther(balance);

        const connectedWallet: ConnectedWallet = {
            smartAccount: finalSmartAccount,
            publicClient: localPublicClient,
            bundlerClient: localBundlerClient,
            walletClient: localWalletClient,
            eoaAccount: account,
            eoaAddress: account.address,
            smartAccountAddress: finalSmartAccount.address,
            ethBalance: ethBalance
        };

        if (!finalSmartAccount.isDeployed) {
            const allCalls = [
                {
                    to: finalSmartAccount.address,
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
                smartAccountAddress: finalSmartAccount.address,
            };
        }
        return connectedWallet;
    }

    public async userConnectV2(
      tokenId: string, isMe: boolean = false,
    ): Promise<any> {

        let token = tokenId.replace("Bearer ", "").trim().replace(/\s+/g, '');
        const w = await this.walletFromSecret(token, "miapp-v1");

        const account = privateKeyToAccount(w.privateKey as `0x${string}`);
        const localPublicClient = this._initCreatePublicClient();
        const artifact = await this.artifactsService.getArtifactByName("EntryPoint");

        const paymasterClient = createPaymasterClient({
            transport: http("https://rfhfjvwuth.a.pinggy.link"),
        });

        const localBundlerClient = createBundlerClient({
            client: localPublicClient,
            transport: http("https://rfhfjvwuth.a.pinggy.link"),
            chain: baseSepolia,
            paymaster: paymasterClient,
        });

        const smartAccount = await toSimple7702SmartAccount({
            client: localPublicClient,
            owner: account,                       // tu privateKeyToAccount(...)
            entryPoint: { abi: artifact.abi, address: "0xB7781F48e923E557067E873A0fA53B4EdB592fEe", version: '0.7' },   // la versión
            // de tu EntryPoint
        });
        const smartAccountClient = createSmartAccountClient({
            account: smartAccount,
            chain: baseSepolia,
            bundlerTransport: http("https://rfhfjvwuth.a.pinggy.link"),
            paymaster: paymasterClient,
        });


        const address = smartAccount.address;

        const code = (await localPublicClient.getCode({
            address: address,
        })) as `0x${string}`;

        const isCurrentlyDeployed = code && code !== '0x';

        let finalSmartAccount;
        if (isCurrentlyDeployed) {
            finalSmartAccount = await toMetaMaskSmartAccount({
                client: localPublicClient,
                implementation: Implementation.Hybrid,
                address: address,
                signer: { account: account },
            });
        } else {
            finalSmartAccount = smartAccount;
        }

        const balance = await localPublicClient.getBalance({ address });
        const ethBalance = formatEther(balance);

        const connectedWallet: any = {
            smartAccount: finalSmartAccount,
            publicClient: localPublicClient,
            bundlerClient: localBundlerClient,
            ethBalance: ethBalance
        };

        if (!finalSmartAccount.isDeployed) {
            const allCalls = [
                {
                    to: finalSmartAccount.address,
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
                smartAccountAddress: finalSmartAccount.address,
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
