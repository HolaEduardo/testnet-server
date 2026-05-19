import { Body, Controller, Get, Param, Post, Headers, Query } from '@nestjs/common';
import { WalletService } from "../services/walletServices/wallet.service";
import { MessageSignerService } from '../services/signingServices/messageSigner.service';

@Controller('wallet')
export class WalletController {
  constructor(
    private readonly walletService: WalletService,
    private readonly messageSignerService: MessageSignerService,
  ) { }


  @Get('me')
  async getTransactionStatus(@Headers('authorization') authHeader: string) {
    return await this.walletService.userConnectWithToken(authHeader, true);
  }

  @Post('sign-message')
  async signMessage(
    @Headers('authorization') authHeader: string,
    @Body('message') message: string,
  ) {
    console.log(message);
    console.log(authHeader);
    const token = authHeader.replace("Bearer ", "");
    return await this.messageSignerService.signMessage(token, message);
  }
}
