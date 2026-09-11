import { Injectable, Logger } from '@nestjs/common';
import { recoverMessageAddress } from 'viem';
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

@Injectable()
export class MessageSignerService {
  private readonly logger = new Logger(MessageSignerService.name);

  constructor(private walletService: WalletService,
  private readonly operationSenderService: OperationService) {}

  /**
   * Signs an arbitrary message with the SmartAccount of the user identified by tokenId.
   * Returns the signature and the signer address.
   */
  async signMessage(tokenId: string, message: string, body: any): Promise<{ signature: string; receipt: string;address: string }> {
    const userWallet = await this.walletService.userConnectWithToken(tokenId);

    this.logger.log(`✍️  Signing message for wallet: ${userWallet.smartAccount.address}`)
    const signature = await userWallet.smartAccount.signMessage({ message });

    this.logger.log(`📩 Signature: ${signature}`);
    // Parsear amount evitando errores de punto flotante
    const parts = body.amount.split('.');
    const wholePart = parts[0] || '0';
    const decimalPart = (parts[1] || '').padEnd(body.decimals, '0').slice(0, body.decimals);
    const amountInSmallestUnit = BigInt(wholePart + decimalPart);

    const receipt = await this.operationSenderService.sendOperations(
      userWallet,
      [
        {
          to: body.contractAddress as `0x${string}`,
          abi: ERC20_TRANSFER_ABI as any,
          functionName: 'transfer',
          args: [body.to, amountInSmallestUnit],
        },
      ]
    );
    return {
      signature,
      receipt,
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

