import {
  type BundlerClient,
  type EOAAccount,
  type WalletClient,
} from '../types/wallet.types';
import {
  Implementation,
  ToMetaMaskSmartAccountReturnType,
} from '@metamask/smart-accounts-kit';
import { PublicClient } from 'viem';

export interface ConnectedWallet {
  smartAccount: ToMetaMaskSmartAccountReturnType<Implementation.Hybrid>;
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
