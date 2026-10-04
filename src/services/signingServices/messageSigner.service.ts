import { Injectable, Logger } from '@nestjs/common';
import { parseEther, recoverMessageAddress } from 'viem';
import {WalletService} from '../walletServices/wallet.service';
import { OperationService } from './operation.service';
const ERC20_TRANSFER_ABI = [
  {
    name: 'transfer',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'to', type: 'address' },
      { name: 'amount', type: 'uint256' },
    ],
    outputs: [{ name: '', type: 'bool' }],
  },
] as const;

export interface Endorsement {
  wallet: string;
  signature: string;
}

export interface EndorseResult {
  contentId: string;
  message: string;
  endorsement: Endorsement;
}

// Monto fijo: 0.1 ETH (en wei)
const FIXED_AMOUNT_ETH = '0.1';
const FIXED_VALUE = parseEther(FIXED_AMOUNT_ETH);
@Injectable()
export class MessageSignerService {
  private readonly logger = new Logger(MessageSignerService.name);

  constructor(private walletService: WalletService,
  private readonly operationSenderService: OperationService) {}
  async signMessage(
    tokenId: string,
    message: string | Record<string, any>,
  ): Promise<{ signature: string; receipt: any; sender: string; recipient: string }> {
    // El mensaje puede llegar como string JSON o como objeto
    const messageObj: Record<string, any> =
      typeof message === 'string' ? JSON.parse(message) : message;

    const recipient = messageObj?.authorWallet;
    if (!recipient ) {
      throw new Error(`authorWallet inválido o ausente: ${recipient}`);
    }

    const messageText =
      typeof message === 'string' ? message : JSON.stringify(message);

    const eoaWallet = await this.walletService.userConnectWithEoa(tokenId);

    if (eoaWallet.eoaAccount.address.toLowerCase() === recipient.toLowerCase()) {
      throw new Error('El autor no puede enviarse ETH a sí mismo');
    }

    this.logger.log(
      `💸 Sending ${FIXED_AMOUNT_ETH} ETH from ${eoaWallet.eoaAccount.address} to ${recipient}`,
    );

    const receipt = await this.operationSenderService.sendEOAOperations(eoaWallet, [
      { to: recipient as `0x${string}`, data: '0x', value: FIXED_VALUE },
    ]);

    const signature = await eoaWallet.walletClient.signMessage({
      account: eoaWallet.eoaAccount,
      message: messageText,
    });

    return {
      signature,
      receipt,
      sender: eoaWallet.eoaAccount.address,
      recipient,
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

