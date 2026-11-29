package com.hospital.favorite;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 收藏表（患者收藏医生）
 *
 * @deprecated 收藏功能已下线，首页「常挂号医生」改为按挂号记录自动统计
 *             （见 RegistrationService#listFrequentDoctors）。表结构与实体保留，勿再新增读写。
 */
@Data
@TableName("favorite")
public class Favorite {

    @TableId(type = IdType.AUTO)
    private Long id;
    private Long patientId;
    private Long doctorId;
    private LocalDateTime createTime;
}
