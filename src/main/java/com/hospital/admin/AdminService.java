package com.hospital.admin;

import com.hospital.announcement.Announcement;
import com.hospital.announcement.AnnouncementMapper;
import com.hospital.common.BizException;
import com.hospital.common.PasswordUtil;
import com.hospital.favorite.Favorite;
import com.hospital.favorite.FavoriteMapper;
import com.hospital.knowledge.Knowledge;
import com.hospital.knowledge.KnowledgeMapper;
import com.hospital.notify.EventType;
import com.hospital.notify.RegistrationEventPublisher;
import com.hospital.payment.Payment;
import com.hospital.payment.PaymentMapper;
import com.hospital.registration.Registration;
import com.hospital.registration.RegistrationMapper;
import com.hospital.registration.RegistrationView;
import com.hospital.review.Review;
import com.hospital.review.ReviewMapper;
import com.hospital.schedule.Schedule;
import com.hospital.schedule.ScheduleMapper;
import com.hospital.schedule.SchedulePlan;
import com.hospital.schedule.ScheduleService;
import com.hospital.user.User;
import com.hospital.visit.VisitRecord;
import com.hospital.visit.VisitRecordMapper;
import com.hospital.user.UserMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * 管理端服务 —— 负责人：冯冠丰
 * 科室/医生维护 + 建造者批量放号 + 数据看板 + 公告/患者/排班/订单/知识库/系统设置管理
 */
@Service
public class AdminService {

    private final DepartmentMapper departmentMapper;
    private final DoctorMapper doctorMapper;
    private final UserMapper userMapper;
    private final ScheduleService scheduleService;
    private final ScheduleMapper scheduleMapper;
    private final AnnouncementMapper announcementMapper;
    private final DoctorQueryMapper doctorQueryMapper;
    private final RegistrationMapper registrationMapper;
    private final PaymentMapper paymentMapper;
    private final KnowledgeMapper knowledgeMapper;
    private final RegistrationEventPublisher eventPublisher;
    private final VisitRecordMapper visitRecordMapper;
    private final ReviewMapper reviewMapper;
    private final FavoriteMapper favoriteMapper;

    public AdminService(DepartmentMapper departmentMapper, DoctorMapper doctorMapper,
                        UserMapper userMapper, ScheduleService scheduleService,
                        ScheduleMapper scheduleMapper, AnnouncementMapper announcementMapper,
                        DoctorQueryMapper doctorQueryMapper, RegistrationMapper registrationMapper,
                        PaymentMapper paymentMapper, KnowledgeMapper knowledgeMapper,
                        RegistrationEventPublisher eventPublisher,
                        VisitRecordMapper visitRecordMapper, ReviewMapper reviewMapper,
                        FavoriteMapper favoriteMapper) {
        this.departmentMapper = departmentMapper;
        this.doctorMapper = doctorMapper;
        this.userMapper = userMapper;
        this.scheduleService = scheduleService;
        this.scheduleMapper = scheduleMapper;
        this.announcementMapper = announcementMapper;
        this.doctorQueryMapper = doctorQueryMapper;
        this.registrationMapper = registrationMapper;
        this.paymentMapper = paymentMapper;
        this.knowledgeMapper = knowledgeMapper;
        this.eventPublisher = eventPublisher;
        this.visitRecordMapper = visitRecordMapper;
        this.reviewMapper = reviewMapper;
        this.favoriteMapper = favoriteMapper;
    }

    public List<Department> listDepartments() {
        return departmentMapper.selectList(null);
    }

    public Department getDepartment(Long id) {
        return id == null ? null : departmentMapper.selectById(id);
    }

    public List<Map<String, Object>> listDoctorViews() {
        return doctorMapper.listDoctorViews();
    }

    /** 医生编辑表单回显：医生档案 + 对应账号 */
    public Map<String, Object> getDoctorForEdit(Long id) {
        if (id == null) {
            return null;
        }
        Doctor doctor = doctorMapper.selectById(id);
        if (doctor == null) {
            return null;
        }
        Map<String, Object> map = new HashMap<>();
        map.put("doctor", doctor);
        map.put("user", userMapper.selectById(doctor.getUserId()));
        return map;
    }

    public void saveDepartment(Long id, String name, BigDecimal baseFee, String intro) {
        if (name == null || name.trim().isEmpty()) {
            throw new BizException("科室名称不能为空");
        }
        if (baseFee == null || baseFee.compareTo(BigDecimal.ZERO) < 0) {
            throw new BizException("基础挂号费不合法");
        }
        if (departmentMapper.selectCount(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Department>()
                .eq("name", name.trim())
                .ne(id != null, "id", id)) > 0) {
            throw new BizException("科室名称已存在");
        }
        Department dept = (id == null) ? new Department() : departmentMapper.selectById(id);
        if (dept == null) {
            throw new BizException("科室不存在");
        }
        dept.setName(name.trim());
        dept.setBaseFee(baseFee);
        dept.setIntro(intro);
        if (id == null) {
            departmentMapper.insert(dept);
        } else {
            departmentMapper.updateById(dept);
        }
    }

    /** 新增 / 编辑医生：新增时同时创建登录账号（初始密码 123456），编辑只改档案与姓名电话 */
    @Transactional
    public void saveDoctor(Long id, String username, String realName, Long deptId,
                           String title, BigDecimal titleFee, String phone,
                           String intro, String goodAt) {
        if (realName == null || realName.trim().isEmpty()) {
            throw new BizException("医生姓名不能为空");
        }
        if (deptId == null || departmentMapper.selectById(deptId) == null) {
            throw new BizException("请选择有效科室");
        }
        if (titleFee != null && titleFee.compareTo(BigDecimal.ZERO) < 0) {
            throw new BizException("职称附加费不合法");
        }
        if (id == null) {
            if (username == null || username.trim().isEmpty()) {
                throw new BizException("医生登录名不能为空");
            }
            if (userMapper.selectCount(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<User>()
                    .eq("username", username.trim())) > 0) {
                throw new BizException("登录名已存在");
            }
            User user = new User();
            user.setUsername(username.trim());
            user.setPassword(PasswordUtil.sha256("123456"));
            user.setRealName(realName.trim());
            user.setPhone(phone);
            user.setRole(User.ROLE_DOCTOR);
            userMapper.insert(user);

            Doctor doctor = new Doctor();
            doctor.setUserId(user.getId());
            doctor.setDeptId(deptId);
            doctor.setTitle(title);
            doctor.setTitleFee(titleFee == null ? BigDecimal.ZERO : titleFee);
            doctor.setIntro(intro);
            doctor.setGoodAt(goodAt);
            doctorMapper.insert(doctor);
            return;
        }
        // 编辑：登录名（账号）不允许改，其余信息可维护
        Doctor doctor = doctorMapper.selectById(id);
        if (doctor == null) {
            throw new BizException("医生不存在");
        }
        doctor.setDeptId(deptId);
        doctor.setTitle(title);
        doctor.setTitleFee(titleFee == null ? BigDecimal.ZERO : titleFee);
        doctor.setIntro(intro);
        doctor.setGoodAt(goodAt);
        doctorMapper.updateById(doctor);

        User user = userMapper.selectById(doctor.getUserId());
        if (user != null) {
            user.setRealName(realName.trim());
            user.setPhone(phone);
            userMapper.updateById(user);
        }
    }

    /**
     * 删除医生：连同其号源、号源下的挂号/支付/就诊/评价、收藏以及登录账号一起清理。
     * 整个流程放在一个事务里，避免外键约束报错或留下孤儿数据。
     */
    @Transactional
    public void deleteDoctor(Long id) {
        Doctor doctor = doctorMapper.selectById(id);
        if (doctor == null) {
            throw new BizException("医生不存在");
        }

        // 1. 该医生名下的号源
        List<Schedule> schedules = scheduleMapper.selectList(
                new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Schedule>()
                        .eq("doctor_id", id));
        List<Long> scheduleIds = schedules.stream().map(Schedule::getId).collect(Collectors.toList());

        // 2. 号源下的挂号单及其支付、就诊、评价
        if (!scheduleIds.isEmpty()) {
            List<Registration> regs = registrationMapper.selectList(
                    new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Registration>()
                            .in("schedule_id", scheduleIds));
            List<Long> regIds = regs.stream().map(Registration::getId).collect(Collectors.toList());
            if (!regIds.isEmpty()) {
                paymentMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Payment>()
                        .in("registration_id", regIds));
                visitRecordMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<VisitRecord>()
                        .in("registration_id", regIds));
                reviewMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Review>()
                        .in("registration_id", regIds));
                registrationMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Registration>()
                        .in("id", regIds));
            }
            scheduleMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Schedule>()
                    .in("id", scheduleIds));
        }

        // 3. 兜底清理直接引用该医生的记录（防止历史数据不经过号源关联）
        visitRecordMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<VisitRecord>()
                .eq("doctor_id", id));
        reviewMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Review>()
                .eq("doctor_id", id));
        favoriteMapper.delete(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Favorite>()
                .eq("doctor_id", id));

        // 4. 医生档案与登录账号
        Long userId = doctor.getUserId();
        doctorMapper.deleteById(id);
        if (userId != null) {
            userMapper.deleteById(userId);
        }
    }

    /**
     * 排班放号：演示建造者模式 —— 调用方链式描述计划，校验集中在 build()
     */
    public int generateSchedulePlan(Long doctorId, LocalDate startDate, LocalDate endDate,
                                    List<String> timeSlots, Integer countPerSlot,
                                    boolean skipWeekend) {
        SchedulePlan.Builder builder = new SchedulePlan.Builder()
                .doctor(doctorId)
                .dateRange(startDate, endDate);
        for (String slot : timeSlots) {
            builder.addTimeSlot(slot);
        }
        if (countPerSlot != null) {
            builder.countPerSlot(countPerSlot);
        }
        builder.skipWeekend(skipWeekend);

        SchedulePlan plan = builder.build();   // 非法配置在此统一失败
        return scheduleService.generateSchedules(plan);
    }

    /** 删除科室：科室下还有医生时由外键约束挡住，转为友好提示 */
    public void deleteDepartment(Long id) {
        if (doctorMapper.selectCount(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Doctor>()
                .eq("dept_id", id)) > 0) {
            throw new BizException("该科室下仍有医生，无法删除");
        }
        departmentMapper.deleteById(id);
    }

    public List<Map<String, Object>> countDeptStats() {
        return doctorMapper.countDeptStats();
    }

    // ===== 数据看板 =====

    /** 看板概览：今日挂号、总挂号、总收入、总患者、总医生 */
    public Map<String, Object> dashboardOverview() {
        return doctorQueryMapper.dashboardOverview();
    }

    /** 近7日挂号趋势 */
    public List<Map<String, Object>> regTrend7Days() {
        return regTrend(7);
    }

    /** 近 N 日挂号趋势（看板快捷区间） */
    public List<Map<String, Object>> regTrend(int days) {
        LocalDate end = LocalDate.now();
        int safeDays = days > 0 ? days : 7;
        return regTrend(end.minusDays(safeDays - 1L), end);
    }

    /** 任意日期区间挂号趋势（看板自定义区间）：补齐没有挂号记录的日期为 0 */
    public List<Map<String, Object>> regTrend(LocalDate start, LocalDate end) {
        List<Map<String, Object>> rows = doctorQueryMapper.regTrendBetween(start, end);
        Map<String, Object> countByDay = new LinkedHashMap<>();
        for (Map<String, Object> row : rows) {
            Object day = row.get("day");
            Object cnt = row.get("cnt");
            if (day != null) {
                countByDay.put(String.valueOf(day), cnt == null ? 0L : cnt);
            }
        }

        List<Map<String, Object>> result = new ArrayList<>();
        LocalDate cursor = start;
        while (!cursor.isAfter(end)) {
            String key = cursor.toString();
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("day", key);
            Object cnt = countByDay.get(key);
            item.put("cnt", cnt == null ? 0L : cnt);
            result.add(item);
            cursor = cursor.plusDays(1);
        }
        return result;
    }

    // ===== 公告管理 =====

    public List<Announcement> listAnnouncements() {
        return announcementMapper.selectList(
                new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Announcement>()
                        .orderByDesc("create_time"));
    }

    public void saveAnnouncement(String title, String content) {
        if (title == null || title.trim().isEmpty()) {
            throw new BizException("公告标题不能为空");
        }
        Announcement a = new Announcement();
        a.setTitle(title);
        a.setContent(content);
        a.setCreateTime(java.time.LocalDateTime.now());
        announcementMapper.insert(a);
    }

    public void deleteAnnouncement(Long id) {
        announcementMapper.deleteById(id);
    }

    // ===== 患者管理 =====

    public List<User> listPatients() {
        return userMapper.selectList(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<User>()
                .eq("role", User.ROLE_PATIENT).orderByDesc("create_time"));
    }

    public void togglePatientStatus(Long userId) {
        User u = userMapper.selectById(userId);
        if (u == null) {
            throw new BizException("患者不存在");
        }
        u.setStatus(User.STATUS_DISABLED.equals(u.getStatus())
                ? User.STATUS_ACTIVE : User.STATUS_DISABLED);
        userMapper.updateById(u);
    }

    // ===== 排班管理 =====

    public List<Schedule> listSchedules() {
        return scheduleMapper.selectList(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Schedule>()
                .orderByDesc("work_date").orderByDesc("time_slot"));
    }

    public void deleteSchedule(Long id) {
        Long used = registrationMapper.selectCount(
                new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Registration>()
                        .eq("schedule_id", id));
        if (used != null && used > 0) {
            throw new BizException("该号源已有挂号记录，不能直接删除；如需停诊请将该号源状态改为关闭");
        }
        scheduleMapper.deleteById(id);
    }

    // ===== 订单管理 =====

    public List<RegistrationView> listOrders(String status) {
        return registrationMapper.listAllOrders(status);
    }

    /** 管理员强制退单：未就诊订单取消 + 退款 + 回滚号源 */
    @Transactional
    public void adminRefund(Long registrationId) {
        Registration reg = registrationMapper.selectById(registrationId);
        if (reg == null) {
            throw new BizException("订单不存在");
        }
        if (Registration.STATUS_VISITED.equals(reg.getStatus())
                || Registration.STATUS_CANCELLED.equals(reg.getStatus())) {
            throw new BizException("该订单当前状态不可退单");
        }
        reg.setStatus(Registration.STATUS_CANCELLED);
        registrationMapper.updateById(reg);
        scheduleMapper.restoreRemain(reg.getScheduleId());
        Payment p = paymentMapper.findByRegistrationId(registrationId);
        if (p != null) {
            p.setStatus(Payment.STATUS_REFUNDED);
            paymentMapper.updateById(p);
        }
        // 与患者自助取消保持一致：广播 CANCELLED，让站内信/短信渠道都能通知到患者
        RegistrationView view = registrationMapper.findViewById(registrationId);
        if (view != null) {
            eventPublisher.publish(EventType.CANCELLED, view);
        }
    }

    // ===== 知识库管理 =====

    public List<Knowledge> listKnowledge() {
        return knowledgeMapper.selectList(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Knowledge>()
                .orderByDesc("create_time"));
    }

    public void saveKnowledge(Long id, String keywords, String answer, String category) {
        if (keywords == null || keywords.trim().isEmpty()
                || answer == null || answer.trim().isEmpty()) {
            throw new BizException("关键词与回答不能为空");
        }
        Knowledge k;
        if (id == null) {
            k = new Knowledge();
            k.setCreateTime(java.time.LocalDateTime.now());
        } else {
            k = knowledgeMapper.selectById(id);
            if (k == null) {
                throw new BizException("知识条目不存在，可能已被删除");
            }
        }
        k.setKeywords(keywords);
        k.setAnswer(answer);
        k.setCategory(category == null || category.isEmpty() ? "通用" : category);
        if (id == null) {
            knowledgeMapper.insert(k);
        } else {
            knowledgeMapper.updateById(k);   // 编辑不覆盖创建时间，避免列表排序错乱
        }
    }

    public void deleteKnowledge(Long id) {
        knowledgeMapper.deleteById(id);
    }
}
