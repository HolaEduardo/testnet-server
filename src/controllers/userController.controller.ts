import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { WalletService } from "../services/walletServices/wallet.service";
import { LinealIdentityService } from '../services/deployService/linealIdentity.service';
import { endPoints } from "../../quorum-sdk/src/typescipt";
import {IdentityService} from "../services/userServices/linealIdentity.service";

const base = endPoints;
@Controller(base.identity.base)
export class UserController {

  constructor(
    private readonly identityService: IdentityService,
    private readonly walletService: WalletService,
  ) { }

  @Post(base.identity.createIdentity)
  async mintProfile(
    @Headers('authorization') authHeader: string,
    @Body('identityContractAddress') identityContractAddress: any,
    @Body('username') username: any,
    @Body('address') address: any,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    console.log(username);
    console.log(address);
    console.log(identityContractAddress);
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.identityService.mintProfile(wallet, identityContractAddress.toString(), username, address.toString());
  }

  @Post(base.identity.updateScore)
  async updateScore(
    @Headers('authorization') authHeader: string,
    @Body('identityContractAddress') identityContractAddress: any,
    @Body('nickname') nickname: any,
    @Body('address') address: any,
    @Body('dimensionMame') dimensionMame: any,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.identityService.updateScore(wallet, identityContractAddress, nickname, address, dimensionMame);
  }

  @Post(base.identity.addDimension)
  async addDimension(
    @Headers('authorization') authHeader: string,
    @Body('identityContractAddress') identityContractAddress: any,
    @Body('dto') dto: any,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.identityService.addDimension(wallet, identityContractAddress, dto);
  }
}
