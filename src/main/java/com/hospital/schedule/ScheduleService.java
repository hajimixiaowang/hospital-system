package com.hospital.schedule;

import com.hospital.admin.Doctor;
import com.hospital.admin.DoctorMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * 号源服务 —— 负责人：冯冠丰
 * 建造者构建的排班计划在此落地：逐条调用单例生成器拿唯一编号后入库。
 * （建造者 + 单例两个模式的协作点，答辩演示重点）
 */
@Service
public class ScheduleService {

    private final ScheduleMapper scheduleMapper;
    private final DoctorMapper doctorMapper;

    public ScheduleService(ScheduleMapper scheduleMapper, DoctorMapper doctorMapper) {
        this.scheduleMapper = scheduleMapper;
        this.doctorMapper = doctorMapper;
    }

    /**
     * 按排班计划批量放号。
     * 1. 同一医生同一天同一时段已有号源则跳过（防止刷新页面/重复提交造成重复号源）
     * 2. SchedulePlan.expand() 展开日期 x 时段明细
     * 3. 每条明细通过单例 NumberSourceGenerator 生成全局唯一编号（重启后从库中续接序号）
     *
     * @return 实际新增的号源条数
     */
    @Transactional
    public int generateSchedules(SchedulePlan plan) {
        Doctor doctor = doctorMapper.selectById(plan.getDoctorId());
        if (doctor == null) {
            throw new IllegalArgumentException("医生不存在：doctorId=" + plan.getDoctorId());
        }
        List<Schedule> details = plan.expand();
        NumberSourceGenerator generator = NumberSourceGenerator.getInstance();
        Set<LocalDate> seeded = new HashSet<>();
        int inserted = 0;
        for (Schedule s : details) {
            if (scheduleMapper.countSameSlot(s.getDoctorId(), s.getWorkDate(), s.getTimeSlot()) > 0) {
                continue;
            }
            if (seeded.add(s.getWorkDate())) {
                generator.ensureSequence(s.getWorkDate(), doctor.getDeptId(),
                        scheduleMapper.maxSourceSeq(generator.prefix(s.getWorkDate(), doctor.getDeptId())));
            }
            s.setSourceNo(generator.nextSourceNo(s.getWorkDate(), doctor.getDeptId()));
            scheduleMapper.insert(s);
            inserted++;
        }
        return inserted;
    }

    /** 患者端：可预约号源（含医生、科室信息） */
    public List<ScheduleView> listAvailable() {
        return scheduleMapper.listAvailable();
    }
}
