package com.hospital.schedule;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;

import java.time.LocalDate;
import java.util.List;

@Mapper
public interface ScheduleMapper extends BaseMapper<Schedule> {

    /**
     * 乐观扣号：只有余量 > 0 才扣成功。
     * 并发场景下两个请求同时约最后 1 个号，只有一个 UPDATE 影响行数为 1。
     */
    @Update("UPDATE schedule SET remain_count = remain_count - 1 " +
            "WHERE id = #{id} AND remain_count > 0 AND status = 'OPEN'")
    int deductRemain(@Param("id") Long id);

    /** 取消挂号后回滚号源 */
    @Update("UPDATE schedule SET remain_count = remain_count + 1 WHERE id = #{id}")
    int restoreRemain(@Param("id") Long id);

    /** 患者端联查：可预约号源 + 医生 + 科室 */
    @Select("SELECT s.id, s.source_no, s.work_date, s.time_slot, s.total_count, s.remain_count, " +
            "d.id AS doctorId, u.real_name AS doctorName, dept.name AS deptName, " +
            "d.title, dept.base_fee AS baseFee, d.title_fee AS titleFee, u.id AS doctorUserId " +
            "FROM schedule s " +
            "JOIN doctor d ON s.doctor_id = d.id " +
            "JOIN user u ON d.user_id = u.id " +
            "JOIN department dept ON d.dept_id = dept.id " +
            "WHERE s.work_date >= CURRENT_DATE() AND s.status = 'OPEN' AND s.remain_count > 0 " +
            "ORDER BY s.work_date, dept.id, s.time_slot")
    List<ScheduleView> listAvailable();

    /** 管理端统计：号源总量与剩余 */
    @Select("SELECT COUNT(*) FROM schedule")
    Long countAll();

    @Select("SELECT COALESCE(SUM(remain_count), 0) FROM schedule WHERE work_date >= CURRENT_DATE()")
    Long sumRemainTodayOn();

    /** 号源归属的医生账号 id（接诊时的越权校验用） */
    @Select("SELECT d.user_id FROM schedule s JOIN doctor d ON s.doctor_id = d.id WHERE s.id = #{scheduleId}")
    Long findDoctorUserIdBySchedule(@Param("scheduleId") Long scheduleId);

    /** 同一医生同一天同一时段是否已放过号（批量放号去重用） */
    @Select("SELECT COUNT(*) FROM schedule WHERE doctor_id = #{doctorId} " +
            "AND work_date = #{workDate} AND time_slot = #{timeSlot}")
    int countSameSlot(@Param("doctorId") Long doctorId,
                      @Param("workDate") LocalDate workDate,
                      @Param("timeSlot") String timeSlot);

    /** 该编号前缀下已分配的最大序号（重启后序号续接用，避免撞 source_no 唯一索引） */
    @Select("SELECT COALESCE(MAX(CAST(SUBSTRING(s.source_no, -4) AS UNSIGNED)), 0) " +
            "FROM schedule s WHERE s.source_no LIKE CONCAT(#{prefix}, '%')")
    int maxSourceSeq(@Param("prefix") String prefix);
}
