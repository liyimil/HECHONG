import { IsString, Length } from 'class-validator';

export class BindWechatDto {
  @IsString()
  @Length(1, 512)
  code!: string;
}
