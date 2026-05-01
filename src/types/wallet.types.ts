import { privateKeyToAccount } from 'viem/accounts';
import { createBundlerClient } from 'viem/account-abstraction';
import { createWalletClient } from 'viem';

export type EOAAccount = ReturnType<typeof privateKeyToAccount>;
export type BundlerClient = ReturnType<typeof createBundlerClient>;
export type WalletClient = ReturnType<typeof createWalletClient>;
