import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { OperationService } from '../services/signingServices/operation.service';
@Controller('/institution')
export class InstitutionalController {

  constructor(
    private readonly operationSenderService: OperationService
  ) { }

  @Post('/send-operation')
  async sendInstitutionalOperation(
    @Headers('authorization') authHeader: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.execute(authHeader, args, contractName, contractAddress, functionName);
  }

}