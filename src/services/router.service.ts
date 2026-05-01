import { Injectable } from '@nestjs/common';
import axios from 'axios';

@Injectable()
export class RouteService {
  constructor() {}

  async initPoolRequestToInstitutional(
    dto: { serverList: any[]; calls: any },
    endpoint: string,
  ) {
    for (let i = 0; i < dto.serverList.length; i++) {
      const response = await axios.post(
        `${dto.serverList[i].dns + dto.serverList[i].port}/${endpoint}`,
        { body: dto.calls },
      );
      if (response.status === 201) {
        return response.data;
      }
    }
  }
}
