import {
  type BundlerClient,
  type EOAAccount,
  type WalletClient,
} from '../types/wallet.types';
import { PublicClient } from 'viem';
import { SmartAccount } from 'viem/account-abstraction';

export interface ConnectedWallet {
  smartAccount: SmartAccount;
  eoaAccount: EOAAccount;
  publicClient: PublicClient;
  walletClient: WalletClient;
  bundlerClient: BundlerClient;
  eoaAddress: string;
  smartAccountAddress: string;
  ethBalance?: string;
}
export interface ConnectedEoaWallet {
  eoaAccount: EOAAccount;
  publicClient: PublicClient;
  walletClient: WalletClient;
  eoaAddress: string;
  chain: any;
}
