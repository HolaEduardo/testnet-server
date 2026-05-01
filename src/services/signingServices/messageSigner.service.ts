import { Injectable, Logger } from '@nestjs/common';
import { recoverMessageAddress } from 'viem';
import {WalletService} from '../walletServices/wallet.service';

export interface Endorsement {
  wallet: string;
  signature: string;
}

export interface EndorseResult {
  contentId: string;
  message: string;
  endorsement: Endorsement;
}

@Injectable()
export class MessageSignerService {
  private readonly logger = new Logger(MessageSignerService.name);

  constructor(private walletService: WalletService) {}

  /**
   * Signs an arbitrary message with the SmartAccount of the user identified by tokenId.
   * Returns the signature and the signer address.
   */
  async signMessage(tokenId: string, message: string): Promise<{ signature: string; address: string }> {
    const userWallet = await this.walletService. userConnectWithToken(tokenId);

    this.logger.log(`✍️  Signing message for wallet: ${userWallet.smartAccount.address}`);

    const signature = await userWallet.smartAccount.signMessage({ message });

    this.logger.log(`📩 Signature: ${signature}`);

    return {
      signature,
      address: userWallet.smartAccount.address,
    };
  }

  /**
   * Verifies that a signature was produced by the given address over the given message.
   * Uses ECDSA recovery — valid for EOA-backed SmartAccounts.
   */
  async verifyMessage(address: string, message: string, signature: string): Promise<{ isValid: boolean; recoveredAddress: string }> {
    this.logger.log(`🔍 Verifying signature for address: ${address}`);

    const recoveredAddress = await recoverMessageAddress({
      message,
      signature: signature as `0x${string}`,
    });

    const isValid = recoveredAddress.toLowerCase() === address.toLowerCase();

    this.logger.log(isValid ? `✅ Signature valid — recovered: ${recoveredAddress}` : `❌ Signature invalid — recovered: ${recoveredAddress}`);

    return { isValid, recoveredAddress };
  }

  /**
   * Endorses a piece of content (identified by contentId) by signing the message with the user's SmartAccount.
   * Returns the endorsement object ready to be stored.
   */
  async endorseMessage(tokenId: string, contentId: string, message: string): Promise<EndorseResult> {
    const userWallet = await this.walletService. userConnectWithToken(tokenId);

    this.logger.log(`👍 User ${userWallet.smartAccount.address} endorsing content: ${contentId}`);

    const endorsePayload = `${contentId}:${message}`;
    const signature = await userWallet.smartAccount.signMessage({ message: endorsePayload });

    this.logger.log(`📩 Endorsement signature: ${signature}`);

    return {
      contentId,
      message,
      endorsement: {
        wallet: userWallet.smartAccount.address,
        signature,
      },
    };
  }
}

