"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
require("dotenv/config");
require("@nomicfoundation/hardhat-toolbox-viem");
exports.default = {
    solidity: {
        version: "0.8.30",
        settings: {
            optimizer: {
                enabled: true,
                runs: 200,
            },
            viaIR: true,
        },
    },
    networks: {
        hardhat: {
            type: "edr-simulated",
        },
        base: {
            type: "http",
            url: "https://mainnet.base.org",
            accounts: process.env.MNEMONIC
                ? {
                    mnemonic: process.env.MNEMONIC,
                }
                : process.env.PRIVATE_KEY
                    ? [process.env.PRIVATE_KEY]
                    : [],
            chainId: 8453,
        },
        baseSepolia: {
            type: "http",
            url: "https://sepolia.base.org",
            accounts: process.env.MNEMONIC
                ? {
                    mnemonic: process.env.MNEMONIC,
                }
                : process.env.PRIVATE_KEY
                    ? [process.env.PRIVATE_KEY]
                    : [],
            chainId: 84532,
        },
    },
    etherscan: {
        apiKey: {
            base: process.env.BASESCAN_API_KEY,
            baseSepolia: process.env.BASESCAN_API_KEY,
        },
        customChains: [
            {
                network: "base",
                chainId: 8453,
                urls: {
                    apiURL: "https://api.basescan.org/api",
                    browserURL: "https://basescan.org",
                },
            },
            {
                network: "baseSepolia",
                chainId: 84532,
                urls: {
                    apiURL: "https://api-sepolia.basescan.org/api",
                    browserURL: "https://sepolia.basescan.org",
                },
            },
        ],
    },
};
//# sourceMappingURL=hardhat.config.js.map