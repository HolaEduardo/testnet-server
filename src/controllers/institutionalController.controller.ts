import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { LinealInstitutionalService } from "../services/institutionalServices/linealInstitutional.service";
@Controller('/institution')
export class InstitutionalController {

  constructor(
    private readonly institutionalService: LinealInstitutionalService,
  ) { }

  @Post('/send-operation')
  async sendInstitutionalOperation(
    @Headers('authorization') authHeader: string,
    @Body('contractAddress') contractAddress: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.institutionalService.sendInstitutionalOperation(contractAddress, args, authHeader, functionName);
  }

}