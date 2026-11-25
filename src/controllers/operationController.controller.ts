import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { OperationService } from '@linealqorum/nestjs/dist/services/signing/operation.service';

@Controller('/operation')
export class InstitutionalController {
  constructor(private readonly operationSenderService: OperationService) { }

  @Post('/only-qorum')
  async sendInstitutionalOperation(
      @Headers('authorization') authorization: string,
      @Body('contractAddress') contractAddress: string,
      @Body('contractName') contractName: string,
      @Body('functionName') functionName: string,
      @Body('args') args: any[],
      @Body('bundler_url') bundlerUrl?: string | undefined,
  ) {
    if (!authorization) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.execute(authorization, args, contractName, contractAddress, functionName, bundlerUrl);
  }

  @Post('/only-servers')
  async sendOnlyServers(
      @Headers('authorization') authorization: string,
      @Body('contractAddress') contractAddress: string,
      @Body('contractName') contractName: string,
      @Body('functionName') functionName: string,
      @Body('args') args: any[],
      @Body('bundler_url') bundlerUrl?: string | undefined,
  ) {
    if (!authorization) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeOnlyServers(authorization, args, contractName, contractAddress, functionName, bundlerUrl);
  }

  @Post('/user-operation')
  async userOperation(
    @Headers('authorization') authorization: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authorization) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeTransactionV2(authorization, args, contractName, contractAddress, functionName);
  }

  @Post('/v2/only-qorum')
  async sendInstitutionalOperationV2(
      @Headers('authorization') authorization: string,
      @Body('contractAddress') contractAddress: string,
      @Body('contractName') contractName: string,
      @Body('functionName') functionName: string,
      @Body('args') args: any[],
  ) {
    if (!authorization) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeTransactionV2(authorization, args, contractName, contractAddress, functionName);
  }

  @Post('/v2/only-servers')
  async sendOnlyServersV2(
      @Headers('authorization') authorization: string,
      @Body('contractAddress') contractAddress: string,
      @Body('contractName') contractName: string,
      @Body('functionName') functionName: string,
      @Body('args') args: any[],
  ) {
    if (!authorization) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeTransactionV2(authorization, args, contractName, contractAddress, functionName);
  }

  @Post('/v2/user-operation')
  async userOperationV2(
    @Headers('authorization') authorization: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authorization) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeTransactionV2(authorization, args, contractName, contractAddress, functionName);
  }
}