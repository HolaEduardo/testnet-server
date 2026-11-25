import { Injectable, Logger } from '@nestjs/common';
import { parseEther } from 'viem';
import {WalletService} from '../walletServices/wallet.service';
import { OperationService } from './operation.service';

export interface Endorsement {
  wallet: string;
  signature: string;
}

const FIXED_AMOUNT_ETH = '0.1';
const FIXED_VALUE = parseEther(FIXED_AMOUNT_ETH);
@Injectable()
export class MessageSignerService {
  private readonly logger = new Logger(MessageSignerService.name);

  constructor(private walletService: WalletService,
  private readonly operationSenderService: OperationService) {}
  async signMessage(
    authHeader: string,
    message: string | Record<string, any>,
    bundlerUrl: string | undefined
  ): Promise<{ signature: string; receipt: any; sender: string; recipient: string }> {
    const messageObj: Record<string, any> =
      typeof message === 'string' ? JSON.parse(message) : message;

    const recipient = messageObj?.authorWallet;
    if (!recipient ) {
      throw new Error(`authorWallet inválido o ausente: ${recipient}`);
    }

    const messageText =
      typeof message === 'string' ? message : JSON.stringify(message);
    let token: any = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    token = token.split("_");
    const eoaWallet = await this.walletService.userConnect(token[0], token [1], false, bundlerUrl);

    if (eoaWallet.eoaAccount.address.toLowerCase() === recipient.toLowerCase()) {
      throw new Error('El autor no puede enviarse ETH a sí mismo');
    }

    this.logger.log(
      `Sending ${FIXED_AMOUNT_ETH} ETH from ${eoaWallet.eoaAccount.address} to ${recipient}`,
    );

    const receipt = await this.operationSenderService.sendOperations(eoaWallet, [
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
}

