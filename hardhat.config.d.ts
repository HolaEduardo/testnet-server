import "dotenv/config";
import '@nomicfoundation/hardhat-toolbox-viem';
declare const _default: {
    solidity: {
        version: string;
        settings: {
            optimizer: {
                enabled: boolean;
                runs: number;
            };
            viaIR: boolean;
        };
    };
    networks: {
        hardhat: {
            type: string;
        };
        base: {
            type: string;
            url: string;
            accounts: string[] | {
                mnemonic: string;
            };
            chainId: number;
        };
        baseSepolia: {
            type: string;
            url: string;
            accounts: string[] | {
                mnemonic: string;
            };
            chainId: number;
        };
    };
    etherscan: {
        apiKey: {
            base: string | undefined;
            baseSepolia: string | undefined;
        };
        customChains: {
            network: string;
            chainId: number;
            urls: {
                apiURL: string;
                browserURL: string;
            };
        }[];
    };
};
export default _default;
