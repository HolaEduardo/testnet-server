import * as dotenv from 'dotenv';

dotenv.config();

// Helper para limpiar direcciones de contratos (remover caracteres extra como '=' al inicio)
const cleanAddress = (
  address: string | undefined,
  defaultValue: string,
): string => {
  if (!address) return defaultValue;
  // Remover cualquier caracter que no sea parte de una dirección hex válida
  const cleaned = address.replace(/^[^0x]*/i, '');
  return cleaned || defaultValue;
};

export const blockchainConfig = {
  network: process.env.BLOCKCHAIN_NETWORK || 'baseSepolia',
  rpcUrl: process.env.BLOCKCHAIN_RPC_URL || 'https://sepolia.base.org',
  chainId: parseInt(process.env.CHAIN_ID || '84532', 10),

  // Contract Addresses (Base Sepolia - Deployed 2025-11-15)
  contracts: {
    // Prioridad: MOCK_USD_ADDRESS > USDC_CONTRACT_ADDRESS > default USDC real
    // Si MOCK_USD_ADDRESS está configurado, usar MockUSD para desarrollo/testing
    // Si no, usar USDC_CONTRACT_ADDRESS o el USDC real de Base Sepolia como fallback
    usdc: cleanAddress(
      process.env.MOCK_USD_ADDRESS || process.env.USDC_CONTRACT_ADDRESS,
      '0x036CbD53842c5426634e7929541eC2318f3dCF7e',
    ),
    popcorns: cleanAddress(
      process.env.POPCORNS_CONTRACT_ADDRESS,
      '0x31e46C4BC4928CFF6D11E440DCbEE327611c7121',
    ),
    dexRouter: cleanAddress(
      process.env.DEX_ROUTER_CONTRACT_ADDRESS,
      '0x2C17fA5d9F7DBa86D10242bDe00C2eb71aa656B9',
    ),
    paymentRouter: cleanAddress(
      process.env.PAYMENT_ROUTER_CONTRACT_ADDRESS,
      '0xc600aD3fA6d5c5C2032DdA320e15FDC45ed7Bbe1',
    ),
    feeSplitter: cleanAddress(
      process.env.FEE_SPLITTER_CONTRACT_ADDRESS,
      '0xfd4831Bb21f9fC93902d7E9768E4D8E9552cDeE4',
    ),
    vaultFactory: cleanAddress(
      process.env.VAULT_FACTORY_CONTRACT_ADDRESS,
      '0xa085dDdf0Ab4219721fA13B3760C66935928e94a',
    ),
    ticketNFT: cleanAddress(process.env.TICKET_NFT_ADDRESS, ''),
  },

  // Wallet Addresses
  wallets: {
    vaultAdmin:
      process.env.VAULT_ADMIN_ADDRESS ||
      '0x71C' + 'b9D944510CD23AA32f49f25643d229EE2B8AB',
    treasury:
      process.env.TREASURY_ADDRESS ||
      '0x9cfaA72533EEc73aC1d2bAf9b85500033F5A7a7B',
    rewardsPool:
      process.env.REWARDS_POOL_ADDRESS ||
      '0x6793282eAE9cc92fF11bCeec2A777035158e8049',
  },

  // Admin Private Key (for deploying vaults)
  adminPrivateKey: process.env.ADMIN_WALLET_PRIVATE_KEY || '',

  // Gas Settings
  gas: {
    limitDeployVault: parseInt(
      process.env.GAS_LIMIT_DEPLOY_VAULT || '5000000',
      10,
    ),
    priceMultiplier: parseFloat(process.env.GAS_PRICE_MULTIPLIER || '1.1'),
  },
};

// Validation
if (!blockchainConfig.adminPrivateKey) {
  console.warn(
    '⚠️  ADMIN_WALLET_PRIVATE_KEY is not set. Vault deployment will fail.',
  );
}

if (!blockchainConfig.contracts.vaultFactory) {
  throw new Error('❌ VAULT_FACTORY_CONTRACT_ADDRESS is required');
}
