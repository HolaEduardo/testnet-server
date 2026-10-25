import { Body, Controller, Get, Headers, Post } from '@nestjs/common';
import { WalletService } from '../services/walletServices/wallet.service';
import { MessageSignerService } from '../services/signingServices/messageSigner.service';
import { OperationService } from '../services/signingServices/operation.service';
import { encodeFunctionData } from 'viem';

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

@Controller('wallet')
export class WalletController {
  constructor(
    private readonly walletService: WalletService,
    private readonly messageSignerService: MessageSignerService,
    private readonly operationSenderService: OperationService,
  ) { }


  @Get('me')
  async getTransactionStatus(@Headers('authorization') authHeader: string) {
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return {
      address: wallet.smartAccount.address,
      eoaAddress: wallet.eoaAccount.address
    }
  }

  @Get('me-test')
  async getTransactionStatus(@Headers('authorization') authHeader: string) {
    const wallet = await this.walletService.userConnect(authHeader);
    return {
      address: wallet.smartAccount.address,
      eoaAddress: wallet.eoaAccount.address
    }
  }

  @Get('server-identity')
  async getServerIdentity(@Headers('authorization') authHeader: string) {
    const wallet = await this.walletService.getServerWallet();
    return {
      address: wallet.smartAccount.address,
      eoaAddress: wallet.eoaAccount.address
    }
  }

  @Get('me-qorum')
  async me(@Headers('authorization') authHeader: string) {
    return await this.walletService.userConnectWithEoa(authHeader, true)
  }

  @Post('sign-message')
  async signMessage(
    @Headers('authorization') authHeader: string,
    @Body('message') message: string,
  ) {
    const token = authHeader.replace("Bearer ", "");
    return await this.messageSignerService.signMessage(token, message);
  }

  @Post('sendTokenTransaction')
  async sendTokenTransaction(
    @Headers('authorization') authHeader: string,
    @Body() body: { to: string; amount: string; contractAddress: string; decimals: number },
  ) {
    const wallet = await this.walletService.userConnectWithToken(authHeader);

    // Parsear amount evitando errores de punto flotante
    const parts = body.amount.split('.');
    const wholePart = parts[0] || '0';
    const decimalPart = (parts[1] || '').padEnd(body.decimals, '0').slice(0, body.decimals);
    const amountInSmallestUnit = BigInt(wholePart + decimalPart);

    const receipt = await this.operationSenderService.sendOperations(
      wallet,
      [
        {
          to: body.contractAddress as `0x${string}`,
          abi: ERC20_TRANSFER_ABI as any,
          functionName: 'transfer',
          args: [body.to, amountInSmallestUnit],
        },
      ]
    );

    return JSON.stringify(receipt);
  }

  /**
   * Igual que sendTokenTransaction, pero firma y envía como transacción EOA
   * en vez de UserOperation (sin pasar por el bundler/smart account).
   */
  @Post('sendTokenTransactionEOA')
  async sendTokenTransactionEOA(
    @Headers('authorization') authHeader: string,
    @Body() body: { to: string; amount: string; contractAddress: string; decimals: number },
  ) {
    const wallet = await this.walletService.userConnectWithEoa(authHeader);

    // Parsear amount evitando errores de punto flotante
    const parts = body.amount.split('.');
    const wholePart = parts[0] || '0';
    const decimalPart = (parts[1] || '').padEnd(  18, '0').slice(0, 18);
    const amountInSmallestUnit = BigInt(wholePart + decimalPart);

    const data = encodeFunctionData({
      abi: ERC20_TRANSFER_ABI,
      functionName: 'transfer',
      args: [body.to as `0x${string}`, amountInSmallestUnit],
    });

    const receipt = await this.operationSenderService.sendEOAOperations(
      wallet,
      [
        {
          to: body.contractAddress as `0x${string}`,
          data,
          value: 0n,
        },
      ]
    );

    return JSON.stringify(receipt);
  }
}
