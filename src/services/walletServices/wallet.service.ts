import { forwardRef, Inject, Injectable, Logger } from '@nestjs/common';
import { Implementation, toMetaMaskSmartAccount } from '@metamask/smart-accounts-kit';
import { createPublicClient, createWalletClient, formatEther, http, keccak256, type PublicClient, toHex } from 'viem';
import { privateKeyToAccount } from 'viem/accounts';
import { createBundlerClient, createPaymasterClient } from 'viem/account-abstraction';
import { baseSepolia } from 'viem/chains';
import { Chain } from 'viem';
import { Web3Auth } from '@web3auth/node-sdk';
import { ConnectedEoaWallet, ConnectedWallet } from '../../interfaces/wallet.interface';
import { OperationService } from '../signingServices/operation.service';
import {machineId, machineIdSync} from 'node-machine-id';
import { Wallet, scrypt, toUtf8Bytes } from "ethers";
import axios from 'axios';

interface Web3AuthProvider {
    request: (params: { method: string }) => Promise<string>;
}

interface Web3AuthConnectResult {
    provider: Web3AuthProvider;
}

@Injectable()
export class WalletService {
    private isInitialized = false;
    private readonly logger = new Logger(WalletService.name);
    private web3auth: Web3Auth;
    private serverWallet: any = undefined;
    private readonly VERIFIER_NAME = 'qorum';
    private readonly PIMLICO_API_KEY = 'pim_7Ax7xD2ZgVQ7MKDmtLbiNF';
    private readonly BUNDLER_URL = `https://api.pimlico.io/v2/84532/rpc?apikey=${this.PIMLICO_API_KEY}`;

    constructor(
      @Inject(forwardRef(() => OperationService))
      private readonly operationService: OperationService,
    ) {}

    async initializeWeb3Auth(): Promise<void> {
        if (this.isInitialized) {
            this.logger.log('Web3Auth already initialized');
            return;
        }

        const jitter = Math.floor(Math.random() * 2000);
        await this._delay(jitter);

        try {
            this.web3auth = new Web3Auth({
                clientId: 'BFsWNcLGnBBS7NHMI-iFBdVuaNOEoIkNsl9YRI4E6aD02bM__Ulgl9QfoXkqnvHLBsxHj0_Rg9RKEOK94vWzDkA',
                web3AuthNetwork: 'sapphire_devnet',
                defaultChainId: "0x14a34"
            });
            this.logger.log('Initializing LinealQorum SDK...');
            await this.web3auth.init();
            this.logger.log('Wallet initialized');
            this.logger.log('Connecting to Web3Auth wallet provider...');
            this.logger.log('Server Wallet Connection Established');
        } catch (error) {
            this.logger.error(`Failed to initialize Web3Auth: ${error.message}`);
            if (error.stack) this.logger.debug(error.stack);
        }
    }

    private _delay(ms: number): Promise<void> {
        return new Promise((resolve) => setTimeout(resolve, ms));
    }


    public async getServerWallet() {
        if (this.serverWallet === undefined) {
            const id = await machineId();
            this.serverWallet = await this.userConnectWithToken(id);

            return this.serverWallet;
        }
        return this.serverWallet;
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

    public async userConnectWithToken(
      tokenId: string, isMe: boolean = false,
    ): Promise<ConnectedWallet | any> {
        if (!this.web3auth) {
            throw new Error(
              'Web3Auth not initialized. please wait for server start.',
            );
        }

        let token = tokenId.replace("Bearer ", "").trim().replace(/\s+/g, '');

        // Si es un token de prueba (como "somosqorum") y no un JWT real (que siempre tiene puntos)
        if (!token.includes('.')) {
            const axios = require('axios');
            this.logger.debug(`Fetching test token for ID: ${token}`);
            const response = await axios.get(`https://auth.qorum.cl/.well-known/test-token?tokenId=${token}`);
            token = response.data.token;
        }

        this.logger.debug(`Connecting to Web3Auth with token length: ${token.length}`);

        const result = (await this.web3auth.connect({
            authConnectionId: this.VERIFIER_NAME,
            idToken: token,
        })) as Web3AuthConnectResult;
        const privateKeyHex = await result.provider.request({
            method: 'private_key',
        });

        const localEoaAccount = privateKeyToAccount(`0x${privateKeyHex}`);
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
            account: localEoaAccount,
            chain: baseSepolia,
            transport: http(),
        });

        const salt = keccak256(toHex(localEoaAccount.address));

        const counterfactualSmartAccount = await toMetaMaskSmartAccount({
            client: localPublicClient,
            implementation: Implementation.Hybrid,
            deployParams: [localEoaAccount.address, [], [], []],
            deploySalt: salt,
            signer: { account: localEoaAccount },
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
                signer: { account: localEoaAccount },
            });
        } else {
            finalSmartAccount = counterfactualSmartAccount;
        }

        const balance = await localPublicClient.getBalance({ address });
        const ethBalance = formatEther(balance);
        this.logger.log(`User Balance (Token): ${ethBalance} ETH`);

        const connectedWallet: ConnectedWallet = {
            smartAccount: finalSmartAccount,
            publicClient: localPublicClient,
            bundlerClient: localBundlerClient,
            walletClient: localWalletClient,
            eoaAccount: localEoaAccount,
            eoaAddress: localEoaAccount.address,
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
                eoaAddress: localEoaAccount.address,
                smartAccountAddress: finalSmartAccount.address,
            };
        }
        return connectedWallet;
    }

    /**
     * Conecta una wallet de usuario usando un token JWT proporcionado externamente.
     */
    public async userConnectWithEoa(
      tokenId: string, isMe: boolean = false,
    ): Promise<ConnectedEoaWallet | any> {
        if (!this.web3auth) {
            throw new Error(
              'Web3Auth not initialized. please wait for server start.',
            );
        }

        let token = tokenId.replace("Bearer ", "").trim().replace(/\s+/g, '');


        this.logger.debug(`Connecting to Web3Auth with token length: ${token.length}`);

        const result = (await this.web3auth.connect({
            authConnectionId: this.VERIFIER_NAME,
            idToken: token,
        })) as Web3AuthConnectResult;
        const privateKeyHex = await result.provider.request({
            method: 'private_key',
        });

        const account = privateKeyToAccount(`0x${privateKeyHex}`);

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
            transport: http(),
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
        this.logger.log(`User Balance (Token): ${ethBalance} ETH`);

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
                eoaAddress: account.address,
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
