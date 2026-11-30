-- ============================================================
-- 医院预约挂号与就诊系统 数据库脚本（含演示数据）
-- MySQL 8.0，先执行本脚本建库建表
-- ============================================================
CREATE DATABASE IF NOT EXISTS hospital DEFAULT CHARSET utf8mb4;
USE hospital;

DROP TABLE IF EXISTS favorite;
DROP TABLE IF EXISTS review;
DROP TABLE IF EXISTS payment;
DROP TABLE IF EXISTS announcement;
DROP TABLE IF EXISTS notification;
DROP TABLE IF EXISTS visit_record;
DROP TABLE IF EXISTS registration;
DROP TABLE IF EXISTS schedule;
DROP TABLE IF EXISTS doctor;
DROP TABLE IF EXISTS department;
DROP TABLE IF EXISTS user;

-- 1. 用户表（患者/医生/管理员）
CREATE TABLE user (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  username      VARCHAR(50)  NOT NULL UNIQUE,
  password      VARCHAR(100) NOT NULL,                          -- SHA-256 摘要
  real_name     VARCHAR(50)  NOT NULL,
  phone         VARCHAR(20),
  role          VARCHAR(20)  NOT NULL DEFAULT 'PATIENT',       -- PATIENT/DOCTOR/ADMIN
  patient_type  VARCHAR(20)  DEFAULT 'NORMAL',                 -- NORMAL/INSURANCE/STUDENT
  status        VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',        -- ACTIVE/DISABLED（账号状态）
  create_time   DATETIME     DEFAULT CURRENT_TIMESTAMP
);

-- 2. 科室表（base_fee：计费策略因子一）
CREATE TABLE department (
  id        BIGINT PRIMARY KEY AUTO_INCREMENT,
  name      VARCHAR(50)     NOT NULL UNIQUE,
  base_fee  DECIMAL(10,2)   NOT NULL DEFAULT 10.00,
  intro     VARCHAR(500)
);

-- 3. 医生表（title_fee：计费策略因子二）
CREATE TABLE doctor (
  id        BIGINT PRIMARY KEY AUTO_INCREMENT,
  user_id   BIGINT NOT NULL,
  dept_id   BIGINT NOT NULL,
  title     VARCHAR(30)   NOT NULL,                             -- 主任医师/副主任医师/主治医师
  title_fee DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  intro     VARCHAR(1000),                                      -- 医生简介
  good_at   VARCHAR(500),                                       -- 擅长领域
  FOREIGN KEY (user_id) REFERENCES user(id),
  FOREIGN KEY (dept_id) REFERENCES department(id)
);

-- 4. 号源表（source_no 由单例生成器保证唯一，唯一索引兜底）
CREATE TABLE schedule (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  source_no     VARCHAR(40) NOT NULL UNIQUE,
  doctor_id     BIGINT NOT NULL,
  work_date     DATE NOT NULL,
  time_slot     VARCHAR(20) NOT NULL,                           -- MORNING/AFTERNOON/NIGHT
  total_count   INT NOT NULL,
  remain_count  INT NOT NULL,
  status        VARCHAR(20) NOT NULL DEFAULT 'OPEN',            -- OPEN/CLOSED
  FOREIGN KEY (doctor_id) REFERENCES doctor(id)
);

-- 5. 挂号单表（reg_type 对应工厂方法产品族；fee 由策略模式计算）
CREATE TABLE registration (
  id           BIGINT PRIMARY KEY AUTO_INCREMENT,
  reg_no       VARCHAR(40) NOT NULL UNIQUE,
  reg_type     VARCHAR(20) NOT NULL,                            -- NORMAL/EXPERT/EMERGENCY
  patient_id   BIGINT NOT NULL,
  schedule_id  BIGINT NOT NULL,
  fee          DECIMAL(10,2) NOT NULL,
  status       VARCHAR(20) NOT NULL DEFAULT 'BOOKED',           -- BOOKED/PAID/CANCELLED/VISITED
  create_time  DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (patient_id) REFERENCES user(id),
  FOREIGN KEY (schedule_id) REFERENCES schedule(id)
);

-- 6. 支付记录表（挂号后模拟支付）
CREATE TABLE payment (
  id              BIGINT PRIMARY KEY AUTO_INCREMENT,
  registration_id BIGINT NOT NULL UNIQUE,
  patient_id      BIGINT NOT NULL,
  amount          DECIMAL(10,2) NOT NULL,
  method          VARCHAR(20) NOT NULL DEFAULT 'BALANCE',       -- BALANCE/ALIPAY/WECHAT
  status          VARCHAR(20) NOT NULL DEFAULT 'PAID',          -- PAID/REFUNDED
  pay_time        DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (registration_id) REFERENCES registration(id),
  FOREIGN KEY (patient_id) REFERENCES user(id)
);

-- 7. 就诊记录表（各环节时间戳记录模板方法流程轨迹）
CREATE TABLE visit_record (
  id               BIGINT PRIMARY KEY AUTO_INCREMENT,
  registration_id  BIGINT NOT NULL UNIQUE,
  doctor_id        BIGINT NOT NULL,
  sign_in_time     DATETIME,
  inquiry_time     DATETIME,
  exam_time        DATETIME,
  prescribe_time   DATETIME,
  finish_time      DATETIME,
  diagnosis        VARCHAR(1000),
  prescription     VARCHAR(1000),
  FOREIGN KEY (registration_id) REFERENCES registration(id),
  FOREIGN KEY (doctor_id) REFERENCES doctor(id)
);

-- 8. 就诊评价表（就诊完成后患者打分）
CREATE TABLE review (
  id              BIGINT PRIMARY KEY AUTO_INCREMENT,
  registration_id BIGINT NOT NULL UNIQUE,
  patient_id      BIGINT NOT NULL,
  doctor_id       BIGINT NOT NULL,
  rating          INT NOT NULL,                                 -- 1~5 星
  content         VARCHAR(1000),
  create_time     DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (registration_id) REFERENCES registration(id),
  FOREIGN KEY (patient_id) REFERENCES user(id),
  FOREIGN KEY (doctor_id) REFERENCES doctor(id)
);

-- 9. 通知表（观察者模式的站内信落地）
CREATE TABLE notification (
  id          BIGINT PRIMARY KEY AUTO_INCREMENT,
  user_id     BIGINT NOT NULL,
  type        VARCHAR(30) NOT NULL,                             -- BOOKED/CANCELLED/REMIND/VISIT_FINISHED
  title       VARCHAR(100),
  content     VARCHAR(500),
  status      VARCHAR(20) NOT NULL DEFAULT 'UNREAD',            -- UNREAD/READ
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES user(id)
);

-- 10. 公告表
CREATE TABLE announcement (
  id          BIGINT PRIMARY KEY AUTO_INCREMENT,
  title       VARCHAR(100) NOT NULL,
  content     VARCHAR(2000),
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 11. 收藏表（患者收藏医生）
CREATE TABLE favorite (
  id          BIGINT PRIMARY KEY AUTO_INCREMENT,
  patient_id  BIGINT NOT NULL,
  doctor_id   BIGINT NOT NULL,
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uk_fav (patient_id, doctor_id),
  FOREIGN KEY (patient_id) REFERENCES user(id),
  FOREIGN KEY (doctor_id) REFERENCES doctor(id)
);

-- 12. AI 助手知识库表（检索式问答：管理员维护，关键词匹配作答）
CREATE TABLE knowledge (
  id          BIGINT PRIMARY KEY AUTO_INCREMENT,
  keywords    VARCHAR(500) NOT NULL,                            -- 命中关键词，逗号分隔
  answer      VARCHAR(2000) NOT NULL,                           -- 命中后的回答
  category    VARCHAR(30) DEFAULT '通用',                       -- 分类：挂号/费用/就诊/通用
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 13. 系统设置表（键值对）
CREATE TABLE setting (
  id           BIGINT PRIMARY KEY AUTO_INCREMENT,
  setting_key  VARCHAR(50) NOT NULL UNIQUE,                     -- 如 hospital_name
  setting_value VARCHAR(200) NOT NULL,
  remark       VARCHAR(200)
);

-- ============================================================
-- 演示数据
-- 密码均为 123456（admin 为 admin123），SHA-256 后入库
-- ============================================================

-- 账号：
--   管理员 admin / admin123
--   医生   zhangwei(内科·主任医师张伟) / lisi(外科·副主任医师李强) / wangfang(儿科·主治医师王芳)
--          / jiuzhen(急诊·主治医师陈急)，密码均为 123456
--   患者   p1(普通) / p2(医保) / p3(学生)，密码 123456
INSERT INTO user (id, username, password, real_name, phone, role, patient_type, status) VALUES
(1, 'admin',     '240be518fabd2724ddb6f04eeb1da5967448d7e831c08c8fa822809f74c720a9', '系统管理员', '13800000000', 'ADMIN',    NULL, 'ACTIVE'),
(2, 'zhangwei',  '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '张伟', '13811112222', 'DOCTOR', NULL, 'ACTIVE'),
(3, 'lisi',      '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '李强', '13833334444', 'DOCTOR', NULL, 'ACTIVE'),
(4, 'wangfang',  '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '王芳', '13855556666', 'DOCTOR', NULL, 'ACTIVE'),
(5, 'jiuzhen',   '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '陈急', '13877778888', 'DOCTOR', NULL, 'ACTIVE'),
(6, 'p1',        '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '赵小明', '13900000001', 'PATIENT', 'NORMAL', 'ACTIVE'),
(7, 'p2',        '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '钱医保', '13900000002', 'PATIENT', 'INSURANCE', 'ACTIVE'),
(8, 'p3',        '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '孙学生', '13900000003', 'PATIENT', 'STUDENT', 'ACTIVE');

INSERT INTO department (id, name, base_fee, intro) VALUES
(1, '内科', 10.00, '呼吸、消化、心血管等内科常见病诊治'),
(2, '外科', 15.00, '普外、骨科、创伤修复等手术治疗'),
(3, '儿科', 12.00, '0~14岁儿童常见病、多发病诊治'),
(4, '急诊', 20.00, '24小时急危重症接诊，优先处置');

INSERT INTO doctor (id, user_id, dept_id, title, title_fee, intro, good_at) VALUES
(1, 2, 1, '主任医师',   30.00, '从事内科临床工作 30 余年，博士生导师，学科带头人。', '高血压、冠心病、慢性胃炎'),
(2, 3, 2, '副主任医师', 20.00, '外科微创手术方向资深专家，累计完成手术 5000 余例。', '腹腔镜微创、疝气修复、创伤骨科'),
(3, 4, 3, '主治医师',   10.00, '儿科常见病诊治经验丰富，亲和力强，深受家长信赖。', '小儿呼吸道感染、腹泻、生长发育评估'),
(4, 5, 4, '主治医师',   10.00, '急诊一线值守医生，处置急危重症经验丰富。', '急性胸痛、创伤急救、心肺复苏');

-- 号源：今明两天各时段有号（work_date 用 CURRENT_DATE 偏移，任何时间执行都有号可约）
INSERT INTO schedule (source_no, doctor_id, work_date, time_slot, total_count, remain_count, status) VALUES
('NS-DEMO-0001', 1, CURRENT_DATE() + INTERVAL 0 DAY, 'MORNING',   20, 20, 'OPEN'),
('NS-DEMO-0002', 1, CURRENT_DATE() + INTERVAL 0 DAY, 'AFTERNOON', 20, 20, 'OPEN'),
('NS-DEMO-0003', 1, CURRENT_DATE() + INTERVAL 1 DAY, 'MORNING',   20, 20, 'OPEN'),
('NS-DEMO-0004', 1, CURRENT_DATE() + INTERVAL 1 DAY, 'NIGHT',     10, 10, 'OPEN'),
('NS-DEMO-0005', 2, CURRENT_DATE() + INTERVAL 0 DAY, 'MORNING',   15, 15, 'OPEN'),
('NS-DEMO-0006', 2, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 15, 15, 'OPEN'),
('NS-DEMO-0007', 3, CURRENT_DATE() + INTERVAL 0 DAY, 'AFTERNOON', 25, 25, 'OPEN'),
('NS-DEMO-0008', 3, CURRENT_DATE() + INTERVAL 1 DAY, 'MORNING',   25, 25, 'OPEN'),
('NS-DEMO-0009', 4, CURRENT_DATE() + INTERVAL 0 DAY, 'NIGHT',     12, 12, 'OPEN');

INSERT INTO announcement (title, content) VALUES
('关于优化门诊预约挂号服务的通知', '为改善就医体验，我院已全面开通线上预约挂号，支持普通门诊、专家门诊与急诊三种类型。请患者朋友提前预约，按号就诊。'),
('医保患者挂号费结算政策说明', '医保患者在线上预约挂号时，系统将自动按 8 折结算挂号费；学生患者凭有效学生证可享 5 折优惠，请提前完善患者类型信息。'),
('夜间门诊开诊公告', '为方便上班族就诊，我院内科、急诊开设夜间门诊（18:00-21:00），夜间时段挂号费在上浮 20% 的基础上执行，请合理安排就诊时间。');

-- AI 助手知识库种子（关键词 -> 回答，管理端可维护）
INSERT INTO knowledge (keywords, answer, category) VALUES
('挂号,预约,怎么挂号,如何预约', '您好！预约挂号流程：1.登录后进入"预约挂号"；2.选择医生查看可约排班；3.选择号源与挂号类型（普通/专家/急诊）提交；4.在"我的订单"中完成支付即预约成功。就诊当天请提前15分钟到院签到。', '挂号'),
('退号,取消预约,退款,退挂号', '您好！就诊前可在"我的订单"中取消预约，号源立即释放；已支付的订单取消后挂号费将自动原路退款（1~3个工作日到账）。已就诊的订单无法取消。', '挂号'),
('费用,多少钱,挂号费,价格', '挂号费 = 科室基础费 + 医生职称附加费，再按患者类型结算：普通患者全额、医保患者8折、学生患者5折；夜间时段（18:00-21:00）统一上浮20%。下单前页面会显示您的实时应付金额。', '费用'),
('医保,医保报销,社保', '医保患者挂号费自动按8折结算，请先在"个人中心-个人资料"中把患者类型设为"医保患者"。挂号费发票可凭就诊记录到收费窗口补打。', '费用'),
('学生,学生证,学生优惠', '学生患者凭有效学生证可享挂号费5折优惠。请先在"个人中心-个人资料"中把患者类型设为"学生患者"，系统结算时自动打折。', '费用'),
('夜间,晚上,夜诊', '我院内科、急诊开设夜间门诊（18:00-21:00）。夜间时段挂号费统一上浮20%。夜间看病请直接在"预约挂号"中选择夜间时段号源。', '就诊'),
('急诊,急救,紧急', '急诊科24小时接诊，支持线上预约急诊号（优先处置）。如遇突发危重情况，请立即拨打120或直接前往急诊科，不要等待线上预约。', '就诊'),
('感冒,发烧,头疼,看什么科,推荐科室', '感冒、发烧、头疼等常见症状建议挂内科；儿童（0~14岁）建议挂儿科；外伤、骨折建议挂外科；症状危重请挂急诊。您可在"医生科室"中按科室浏览医生并挂号。', '就诊'),
('时间,几点,上班,开诊', '门诊开诊时间：上午 8:00-12:00，下午 14:00-17:30，夜间门诊 18:00-21:00。请在号源对应时段开始前15分钟到院签到候诊。', '就诊'),
('地址,位置,在哪,怎么去', '我院位于健康路1号（详见登录页页脚），可乘 3 路/18 路公交到"医院站"下车。停车场位于门诊楼负一层，就诊可免费停车2小时。', '通用'),
('签到,报到,候诊,取号', '就诊当天请在对应时段开始前15分钟，到科室分诊台出示挂号单号完成签到，系统按签到顺序候诊（急诊优先处置）。', '就诊');

-- 系统设置种子
INSERT INTO setting (setting_key, setting_value, remark) VALUES
('hospital_name', '仁和医院', '医院名称（显示在页面品牌区）'),
('service_phone', '080-1234-5678', '客服电话'),
('reg_advance_days', '7', '可提前预约天数'),
('hospital_address', '健康路1号（门诊楼）', '医院地址');

-- 增量演示数据：以下为扩充数据（科室/医生/号源/挂号/就诊/评价等）
-- ===== 账号：患者15 + 医生10（密码 123456） =====
INSERT INTO user (id, username, password, real_name, phone, role, patient_type, status) VALUES
(9, 'p4', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '李文博', '13812345001', 'PATIENT', 'NORMAL', 'ACTIVE'),
(10, 'p5', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '周慧敏', '13812345002', 'PATIENT', 'INSURANCE', 'ACTIVE'),
(11, 'p6', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '吴嘉怡', '13812345003', 'PATIENT', 'STUDENT', 'ACTIVE'),
(12, 'p7', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '郑浩然', '13812345004', 'PATIENT', 'NORMAL', 'ACTIVE'),
(13, 'p8', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '孙丽娜', '13812345005', 'PATIENT', 'INSURANCE', 'ACTIVE'),
(14, 'p9', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '何俊杰', '13812345006', 'PATIENT', 'STUDENT', 'ACTIVE'),
(15, 'p10', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '高晓彤', '13812345007', 'PATIENT', 'NORMAL', 'ACTIVE'),
(16, 'p11', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '林子轩', '13812345008', 'PATIENT', 'INSURANCE', 'ACTIVE'),
(17, 'p12', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '黄雅雯', '13812345009', 'PATIENT', 'STUDENT', 'ACTIVE'),
(18, 'p13', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '徐建国', '13812345010', 'PATIENT', 'NORMAL', 'ACTIVE'),
(19, 'p14', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '马思远', '13812345011', 'PATIENT', 'INSURANCE', 'ACTIVE'),
(20, 'p15', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '朱欣悦', '13812345012', 'PATIENT', 'STUDENT', 'ACTIVE'),
(21, 'p16', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '胡志强', '13812345013', 'PATIENT', 'NORMAL', 'ACTIVE'),
(22, 'p17', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '郭佳宁', '13812345014', 'PATIENT', 'INSURANCE', 'ACTIVE'),
(23, 'p18', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '罗晨曦', '13812345015', 'PATIENT', 'STUDENT', 'ACTIVE'),
(24, 'liuyang', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '刘洋', '13912345001', 'DOCTOR', NULL, 'ACTIVE'),
(25, 'chenjing', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '陈静', '13912345002', 'DOCTOR', NULL, 'ACTIVE'),
(26, 'zhaomin', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '赵敏', '13912345003', 'DOCTOR', NULL, 'ACTIVE'),
(27, 'sunli', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '孙立', '13912345004', 'DOCTOR', NULL, 'ACTIVE'),
(28, 'zhouhua', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '周华', '13912345005', 'DOCTOR', NULL, 'ACTIVE'),
(29, 'wubin', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '吴斌', '13912345006', 'DOCTOR', NULL, 'ACTIVE'),
(30, 'xulina', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '徐丽娜', '13912345007', 'DOCTOR', NULL, 'ACTIVE'),
(31, 'hegang', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '何刚', '13912345008', 'DOCTOR', NULL, 'ACTIVE'),
(32, 'guoyan', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '郭艳', '13912345009', 'DOCTOR', NULL, 'ACTIVE'),
(33, 'gaofeng', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', '高峰', '13912345010', 'DOCTOR', NULL, 'ACTIVE');

-- ===== 科室 8 个 =====
INSERT INTO department (id, name, base_fee, intro) VALUES
(5, '妇科', '12.00', '妇科常见病、孕产期保健与产前检查'),
(6, '骨科', '16.00', '骨折、关节、脊柱与运动损伤诊治'),
(7, '眼科', '12.00', '眼表疾病、青少年近视防控与白内障筛查'),
(8, '耳鼻喉科', '12.00', '鼻炎、咽喉炎、中耳炎等耳鼻喉常见病'),
(9, '皮肤科', '10.00', '湿疹、痤疮、荨麻疹等皮肤疾病诊治'),
(10, '口腔科', '15.00', '牙周病、口腔修复与种植牙咨询'),
(11, '中医科', '10.00', '中医内科调理、针灸与脾胃病治疗'),
(12, '神经内科', '15.00', '头痛、眩晕、脑血管病与睡眠障碍');

-- ===== 医生 10 名 =====
INSERT INTO doctor (id, user_id, dept_id, title, title_fee, intro, good_at) VALUES
(5, 24, 5, '主任医师', '30.00', '妇科临床工作 25 年，擅长女性全生命周期健康管理。', '月经不调、妇科炎症、产前检查'),
(6, 25, 6, '副主任医师', '20.00', '骨科微创与关节置换方向，累计完成手术两千余例。', '腰椎间盘突出、骨折修复、关节置换'),
(7, 26, 7, '主治医师', '10.00', '眼科常见病诊疗与青少年近视防控经验丰富。', '近视防控、结膜炎、白内障筛查'),
(8, 27, 8, '副主任医师', '20.00', '耳鼻喉科临床工作 18 年，内镜诊疗技术娴熟。', '鼻炎、咽喉炎、耳鸣、中耳炎'),
(9, 28, 9, '主治医师', '10.00', '专注皮肤科过敏性疾病与痤疮的规范化治疗。', '湿疹、痤疮、荨麻疹、皮肤过敏'),
(10, 29, 10, '主任医师', '30.00', '口腔科主任医师，擅长复杂牙周治疗与口腔修复。', '牙周病、种植牙、口腔修复'),
(11, 30, 11, '副主任医师', '20.00', '中医内科与针灸结合治疗慢性病，注重整体调理。', '中医调理、针灸、脾胃病、失眠'),
(12, 31, 12, '主任医师', '30.00', '神经内科带头人，脑血管病防治与眩晕诊疗经验丰富。', '头痛、眩晕、脑血管病、睡眠障碍'),
(13, 32, 5, '主治医师', '10.00', '妇科常见病与孕产期保健，服务细致耐心。', '妇科常见病、孕产期保健'),
(14, 33, 6, '主治医师', '10.00', '运动医学方向，擅长运动损伤的早期康复。', '运动损伤、关节疼痛、软组织损伤');

-- ===== 可预约号源 44 条（未来7天，含急诊） =====
INSERT INTO schedule (id, source_no, doctor_id, work_date, time_slot, total_count, remain_count, status) VALUES
(10, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(900,4,'0')), 5, CURRENT_DATE(), 'MORNING', 20, 10, 'OPEN'),
(11, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(901,4,'0')), 5, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 18, 'OPEN'),
(12, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(902,4,'0')), 5, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 0, 'CLOSED'),
(13, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(903,4,'0')), 5, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 12, 'OPEN'),
(14, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(904,4,'0')), 6, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(15, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(905,4,'0')), 6, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 9, 'OPEN'),
(16, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(906,4,'0')), 6, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 20, 'OPEN'),
(17, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(907,4,'0')), 6, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 0, 'CLOSED'),
(18, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(7,2,'0'), '-', LPAD(908,4,'0')), 7, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(19, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(7,2,'0'), '-', LPAD(909,4,'0')), 7, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 18, 'OPEN'),
(20, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(7,2,'0'), '-', LPAD(910,4,'0')), 7, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 10, 'OPEN'),
(21, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(7,2,'0'), '-', LPAD(911,4,'0')), 7, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 12, 'OPEN'),
(22, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(8,2,'0'), '-', LPAD(912,4,'0')), 8, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(23, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(8,2,'0'), '-', LPAD(913,4,'0')), 8, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 18, 'OPEN'),
(24, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(8,2,'0'), '-', LPAD(914,4,'0')), 8, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 0, 'CLOSED'),
(25, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(8,2,'0'), '-', LPAD(915,4,'0')), 8, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 6, 'OPEN'),
(26, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(9,2,'0'), '-', LPAD(916,4,'0')), 9, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(27, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(9,2,'0'), '-', LPAD(917,4,'0')), 9, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 18, 'OPEN'),
(28, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(9,2,'0'), '-', LPAD(918,4,'0')), 9, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 20, 'OPEN'),
(29, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(9,2,'0'), '-', LPAD(919,4,'0')), 9, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 12, 'OPEN'),
(30, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(10,2,'0'), '-', LPAD(920,4,'0')), 10, CURRENT_DATE(), 'MORNING', 20, 10, 'OPEN'),
(31, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(10,2,'0'), '-', LPAD(921,4,'0')), 10, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 0, 'CLOSED'),
(32, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(10,2,'0'), '-', LPAD(922,4,'0')), 10, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 20, 'OPEN'),
(33, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(10,2,'0'), '-', LPAD(923,4,'0')), 10, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 12, 'OPEN'),
(34, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(11,2,'0'), '-', LPAD(924,4,'0')), 11, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(35, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(11,2,'0'), '-', LPAD(925,4,'0')), 11, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 9, 'OPEN'),
(36, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(11,2,'0'), '-', LPAD(926,4,'0')), 11, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 20, 'OPEN'),
(37, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(11,2,'0'), '-', LPAD(927,4,'0')), 11, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 12, 'OPEN'),
(38, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(12,2,'0'), '-', LPAD(928,4,'0')), 12, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(39, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(12,2,'0'), '-', LPAD(929,4,'0')), 12, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 18, 'OPEN'),
(40, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(12,2,'0'), '-', LPAD(930,4,'0')), 12, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 10, 'OPEN'),
(41, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(12,2,'0'), '-', LPAD(931,4,'0')), 12, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 12, 'OPEN'),
(42, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(932,4,'0')), 13, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(43, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(933,4,'0')), 13, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 0, 'CLOSED'),
(44, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(934,4,'0')), 13, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 20, 'OPEN'),
(45, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(935,4,'0')), 13, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 6, 'OPEN'),
(46, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(936,4,'0')), 14, CURRENT_DATE(), 'MORNING', 20, 20, 'OPEN'),
(47, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(937,4,'0')), 14, CURRENT_DATE() + INTERVAL 1 DAY, 'AFTERNOON', 18, 18, 'OPEN'),
(48, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(938,4,'0')), 14, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 20, 'OPEN'),
(49, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(939,4,'0')), 14, CURRENT_DATE() + INTERVAL 5 DAY, 'NIGHT', 12, 12, 'OPEN'),
(86, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(980,4,'0')), 4, CURRENT_DATE(), 'MORNING', 10, 10, 'OPEN'),
(87, CONCAT('NS', DATE_FORMAT(CURRENT_DATE(), '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(981,4,'0')), 4, CURRENT_DATE(), 'NIGHT', 10, 10, 'OPEN'),
(88, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 2 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(982,4,'0')), 4, CURRENT_DATE() + INTERVAL 2 DAY, 'AFTERNOON', 10, 10, 'OPEN'),
(89, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 4 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(983,4,'0')), 4, CURRENT_DATE() + INTERVAL 4 DAY, 'NIGHT', 10, 10, 'OPEN');

-- ===== 挂号专属号源 36 条（历史/未来，按挂号类型匹配医生） =====
INSERT INTO schedule (id, source_no, doctor_id, work_date, time_slot, total_count, remain_count, status) VALUES
(50, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 30 DAY, '%Y%m%d'), '-', LPAD(1,2,'0'), '-', LPAD(950,4,'0')), 1, CURRENT_DATE() - INTERVAL 30 DAY, 'MORNING', 20, 0, 'CLOSED'),
(51, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 29 DAY, '%Y%m%d'), '-', LPAD(1,2,'0'), '-', LPAD(951,4,'0')), 1, CURRENT_DATE() - INTERVAL 29 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(52, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 28 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(952,4,'0')), 4, CURRENT_DATE() - INTERVAL 28 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(53, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 27 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(953,4,'0')), 5, CURRENT_DATE() - INTERVAL 27 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(54, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 26 DAY, '%Y%m%d'), '-', LPAD(2,2,'0'), '-', LPAD(954,4,'0')), 2, CURRENT_DATE() - INTERVAL 26 DAY, 'MORNING', 20, 0, 'CLOSED'),
(55, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 25 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(955,4,'0')), 4, CURRENT_DATE() - INTERVAL 25 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(56, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 24 DAY, '%Y%m%d'), '-', LPAD(8,2,'0'), '-', LPAD(956,4,'0')), 8, CURRENT_DATE() - INTERVAL 24 DAY, 'MORNING', 20, 0, 'CLOSED'),
(57, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 23 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(957,4,'0')), 5, CURRENT_DATE() - INTERVAL 23 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(58, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 22 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(958,4,'0')), 4, CURRENT_DATE() - INTERVAL 22 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(59, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 21 DAY, '%Y%m%d'), '-', LPAD(11,2,'0'), '-', LPAD(959,4,'0')), 11, CURRENT_DATE() - INTERVAL 21 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(60, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 20 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(960,4,'0')), 6, CURRENT_DATE() - INTERVAL 20 DAY, 'MORNING', 20, 0, 'CLOSED'),
(61, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 19 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(961,4,'0')), 4, CURRENT_DATE() - INTERVAL 19 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(62, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(962,4,'0')), 14, CURRENT_DATE() + INTERVAL 1 DAY, 'MORNING', 20, 0, 'CLOSED'),
(63, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 2 DAY, '%Y%m%d'), '-', LPAD(8,2,'0'), '-', LPAD(963,4,'0')), 8, CURRENT_DATE() + INTERVAL 2 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(64, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(964,4,'0')), 4, CURRENT_DATE() + INTERVAL 3 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(65, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 4 DAY, '%Y%m%d'), '-', LPAD(3,2,'0'), '-', LPAD(965,4,'0')), 3, CURRENT_DATE() + INTERVAL 4 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(66, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(10,2,'0'), '-', LPAD(966,4,'0')), 10, CURRENT_DATE() + INTERVAL 5 DAY, 'MORNING', 20, 0, 'CLOSED'),
(67, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 6 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(967,4,'0')), 4, CURRENT_DATE() + INTERVAL 6 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(68, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(7,2,'0'), '-', LPAD(968,4,'0')), 7, CURRENT_DATE() + INTERVAL 1 DAY, 'MORNING', 20, 0, 'CLOSED'),
(69, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 2 DAY, '%Y%m%d'), '-', LPAD(11,2,'0'), '-', LPAD(969,4,'0')), 11, CURRENT_DATE() + INTERVAL 2 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(70, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(970,4,'0')), 4, CURRENT_DATE() + INTERVAL 3 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(71, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 4 DAY, '%Y%m%d'), '-', LPAD(10,2,'0'), '-', LPAD(971,4,'0')), 10, CURRENT_DATE() + INTERVAL 4 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(72, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(12,2,'0'), '-', LPAD(972,4,'0')), 12, CURRENT_DATE() + INTERVAL 5 DAY, 'MORNING', 20, 0, 'CLOSED'),
(73, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 6 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(973,4,'0')), 4, CURRENT_DATE() + INTERVAL 6 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(74, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(974,4,'0')), 13, CURRENT_DATE() + INTERVAL 1 DAY, 'MORNING', 20, 0, 'CLOSED'),
(75, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 2 DAY, '%Y%m%d'), '-', LPAD(1,2,'0'), '-', LPAD(975,4,'0')), 1, CURRENT_DATE() + INTERVAL 2 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(76, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(976,4,'0')), 4, CURRENT_DATE() + INTERVAL 3 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(77, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 4 DAY, '%Y%m%d'), '-', LPAD(2,2,'0'), '-', LPAD(977,4,'0')), 2, CURRENT_DATE() + INTERVAL 4 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(78, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 5 DAY, '%Y%m%d'), '-', LPAD(2,2,'0'), '-', LPAD(978,4,'0')), 2, CURRENT_DATE() + INTERVAL 5 DAY, 'MORNING', 20, 0, 'CLOSED'),
(79, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 6 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(979,4,'0')), 4, CURRENT_DATE() + INTERVAL 6 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(80, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 8 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(980,4,'0')), 6, CURRENT_DATE() - INTERVAL 8 DAY, 'MORNING', 20, 0, 'CLOSED'),
(81, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() - INTERVAL 7 DAY, '%Y%m%d'), '-', LPAD(5,2,'0'), '-', LPAD(981,4,'0')), 5, CURRENT_DATE() - INTERVAL 7 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(82, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 1 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(982,4,'0')), 4, CURRENT_DATE() + INTERVAL 1 DAY, 'NIGHT', 20, 0, 'CLOSED'),
(83, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 2 DAY, '%Y%m%d'), '-', LPAD(9,2,'0'), '-', LPAD(983,4,'0')), 9, CURRENT_DATE() + INTERVAL 2 DAY, 'AFTERNOON', 20, 0, 'CLOSED'),
(84, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 3 DAY, '%Y%m%d'), '-', LPAD(6,2,'0'), '-', LPAD(984,4,'0')), 6, CURRENT_DATE() + INTERVAL 3 DAY, 'MORNING', 20, 0, 'CLOSED'),
(85, CONCAT('NS', DATE_FORMAT(CURRENT_DATE() + INTERVAL 4 DAY, '%Y%m%d'), '-', LPAD(4,2,'0'), '-', LPAD(985,4,'0')), 4, CURRENT_DATE() + INTERVAL 4 DAY, 'NIGHT', 20, 0, 'CLOSED');

-- ===== 挂号单 36 条（时间线与号源一致） =====
INSERT INTO registration (id, reg_no, reg_type, patient_id, schedule_id, fee, status, create_time) VALUES
(101, 'NM2026102805000', 'NORMAL', 6, 50, '40.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 33 DAY, INTERVAL 9 HOUR)),
(102, 'EX2026102905001', 'EXPERT', 7, 51, '32.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 32 DAY, INTERVAL 9 HOUR)),
(103, 'ER2026103005002', 'EMERGENCY', 8, 52, '18.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 31 DAY, INTERVAL 9 HOUR)),
(104, 'NM2026103105003', 'NORMAL', 9, 53, '42.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 30 DAY, INTERVAL 9 HOUR)),
(105, 'EX2026110105004', 'EXPERT', 10, 54, '28.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 29 DAY, INTERVAL 9 HOUR)),
(106, 'ER2026110205005', 'EMERGENCY', 11, 55, '18.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 28 DAY, INTERVAL 9 HOUR)),
(107, 'NM2026110305006', 'NORMAL', 12, 56, '32.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 27 DAY, INTERVAL 9 HOUR)),
(108, 'EX2026110405007', 'EXPERT', 13, 57, '33.60', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 26 DAY, INTERVAL 9 HOUR)),
(109, 'ER2026110505008', 'EMERGENCY', 14, 58, '18.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 25 DAY, INTERVAL 9 HOUR)),
(110, 'NM2026110605009', 'NORMAL', 15, 59, '30.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 24 DAY, INTERVAL 9 HOUR)),
(111, 'EX2026110705010', 'EXPERT', 16, 60, '28.80', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 23 DAY, INTERVAL 9 HOUR)),
(112, 'ER2026110805011', 'EMERGENCY', 17, 61, '18.00', 'VISITED', DATE_ADD(CURRENT_DATE() - INTERVAL 22 DAY, INTERVAL 9 HOUR)),
(113, 'NM2026112805012', 'NORMAL', 18, 62, '26.00', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(114, 'EX2026112905013', 'EXPERT', 19, 63, '25.60', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(115, 'ER2026113005014', 'EMERGENCY', 20, 64, '18.00', 'PAID', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(116, 'NM2026120105015', 'NORMAL', 21, 65, '22.00', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(117, 'EX2026120205016', 'EXPERT', 22, 66, '36.00', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(118, 'ER2026120305017', 'EMERGENCY', 23, 67, '18.00', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 3 DAY, INTERVAL 9 HOUR)),
(119, 'NM2026112805018', 'NORMAL', 6, 68, '22.00', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(120, 'EX2026112905019', 'EXPERT', 7, 69, '24.00', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(121, 'ER2026113005020', 'EMERGENCY', 8, 70, '18.00', 'PAID', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(122, 'NM2026120105021', 'NORMAL', 9, 71, '45.00', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(123, 'EX2026120205022', 'EXPERT', 10, 72, '36.00', 'BOOKED', DATE_ADD(CURRENT_DATE() + INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(124, 'ER2026120305023', 'EMERGENCY', 11, 73, '18.00', 'BOOKED', DATE_ADD(CURRENT_DATE() + INTERVAL 3 DAY, INTERVAL 9 HOUR)),
(125, 'NM2026112805024', 'NORMAL', 12, 74, '22.00', 'BOOKED', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(126, 'EX2026112905025', 'EXPERT', 13, 75, '32.00', 'BOOKED', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(127, 'ER2026113005026', 'EMERGENCY', 14, 76, '18.00', 'BOOKED', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(128, 'NM2026120105027', 'NORMAL', 15, 77, '35.00', 'BOOKED', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(129, 'EX2026120205028', 'EXPERT', 16, 78, '28.00', 'BOOKED', DATE_ADD(CURRENT_DATE() + INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(130, 'ER2026120305029', 'EMERGENCY', 17, 79, '18.00', 'BOOKED', DATE_ADD(CURRENT_DATE() + INTERVAL 3 DAY, INTERVAL 9 HOUR)),
(131, 'NM2026111905030', 'NORMAL', 18, 80, '36.00', 'CANCELLED', DATE_ADD(CURRENT_DATE() - INTERVAL 11 DAY, INTERVAL 9 HOUR)),
(132, 'EX2026112005031', 'EXPERT', 19, 81, '33.60', 'CANCELLED', DATE_ADD(CURRENT_DATE() - INTERVAL 10 DAY, INTERVAL 9 HOUR)),
(133, 'ER2026112805032', 'EMERGENCY', 20, 82, '18.00', 'CANCELLED', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(134, 'NM2026112905033', 'NORMAL', 21, 83, '20.00', 'CANCELLED', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(135, 'EX2026113005034', 'EXPERT', 22, 84, '28.80', 'CANCELLED', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(136, 'ER2026120105035', 'EMERGENCY', 23, 85, '18.00', 'CANCELLED', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR));

-- ===== 支付记录 25 条 =====
INSERT INTO payment (id, registration_id, patient_id, amount, method, status, pay_time) VALUES
(101, 101, 6, '40.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 33 DAY, INTERVAL 1 HOUR)),
(102, 102, 7, '32.00', 'ALIPAY', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 32 DAY, INTERVAL 1 HOUR)),
(103, 103, 8, '18.00', 'WECHAT', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 31 DAY, INTERVAL 1 HOUR)),
(104, 104, 9, '42.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 30 DAY, INTERVAL 1 HOUR)),
(105, 105, 10, '28.00', 'ALIPAY', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 29 DAY, INTERVAL 1 HOUR)),
(106, 106, 11, '18.00', 'WECHAT', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 28 DAY, INTERVAL 1 HOUR)),
(107, 107, 12, '32.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 27 DAY, INTERVAL 1 HOUR)),
(108, 108, 13, '33.60', 'ALIPAY', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 26 DAY, INTERVAL 1 HOUR)),
(109, 109, 14, '18.00', 'WECHAT', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 25 DAY, INTERVAL 1 HOUR)),
(110, 110, 15, '30.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 24 DAY, INTERVAL 1 HOUR)),
(111, 111, 16, '28.80', 'ALIPAY', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 23 DAY, INTERVAL 1 HOUR)),
(112, 112, 17, '18.00', 'WECHAT', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 22 DAY, INTERVAL 1 HOUR)),
(113, 113, 18, '26.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 1 HOUR)),
(114, 114, 19, '25.60', 'ALIPAY', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 1 HOUR)),
(115, 115, 20, '18.00', 'WECHAT', 'PAID', DATE_ADD(CURRENT_DATE(), INTERVAL 1 HOUR)),
(116, 116, 21, '22.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 1 HOUR)),
(117, 117, 22, '36.00', 'ALIPAY', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 2 DAY, INTERVAL 1 HOUR)),
(118, 118, 23, '18.00', 'WECHAT', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 3 DAY, INTERVAL 1 HOUR)),
(119, 119, 6, '22.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 1 HOUR)),
(120, 120, 7, '24.00', 'ALIPAY', 'PAID', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 1 HOUR)),
(121, 121, 8, '18.00', 'WECHAT', 'PAID', DATE_ADD(CURRENT_DATE(), INTERVAL 1 HOUR)),
(122, 122, 9, '45.00', 'BALANCE', 'PAID', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 1 HOUR)),
(123, 131, 18, '36.00', 'ALIPAY', 'REFUNDED', DATE_ADD(CURRENT_DATE() - INTERVAL 11 DAY, INTERVAL 1 HOUR)),
(124, 132, 19, '33.60', 'WECHAT', 'REFUNDED', DATE_ADD(CURRENT_DATE() - INTERVAL 10 DAY, INTERVAL 1 HOUR)),
(125, 133, 20, '18.00', 'BALANCE', 'REFUNDED', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 1 HOUR));

-- ===== 就诊记录 12 条（仅专家号含检查环节） =====
INSERT INTO visit_record (id, registration_id, doctor_id, sign_in_time, inquiry_time, exam_time, prescribe_time, finish_time, diagnosis, prescription) VALUES
(1, 101, 1, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 30 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 30 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 30 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 30 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '高血压2级', '苯磺酸氨氯地平片，低盐低脂饮食'),
(2, 102, 1, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 29 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 29 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 29 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 25 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 29 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 29 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '高血压2级', '苯磺酸氨氯地平片，低盐低脂饮食'),
(3, 103, 4, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 28 DAY, '%Y-%m-%d'), ' 19:00:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 28 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 28 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 28 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 60 MINUTE), '急性腹痛待查', '暂予解痉止痛，完善腹部超声检查'),
(4, 104, 5, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 27 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 27 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 27 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 27 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '月经不调', '益母草颗粒，规律作息，复查性激素'),
(5, 105, 2, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 26 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 26 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 26 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 25 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 26 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 26 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '腹股沟疝', '建议择期行疝修补术，避免负重'),
(6, 106, 4, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 25 DAY, '%Y-%m-%d'), ' 19:00:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 25 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 25 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 25 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 60 MINUTE), '急性腹痛待查', '暂予解痉止痛，完善腹部超声检查'),
(7, 107, 8, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 24 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 24 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 24 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 24 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '过敏性鼻炎', '氯雷他定片、鼻用喷雾剂，避免过敏原'),
(8, 108, 5, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 23 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 23 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 23 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 25 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 23 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 23 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '月经不调', '益母草颗粒，规律作息，复查性激素'),
(9, 109, 4, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 22 DAY, '%Y-%m-%d'), ' 19:00:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 22 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 22 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 22 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 60 MINUTE), '急性腹痛待查', '暂予解痉止痛，完善腹部超声检查'),
(10, 110, 11, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 21 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 21 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 21 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 21 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '失眠（心脾两虚）', '归脾丸、针灸调理，睡前少用手机'),
(11, 111, 6, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 20 DAY, '%Y-%m-%d'), ' 08:30:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 20 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 10 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 20 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 25 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 20 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 20 DAY, '%Y-%m-%d'), ' 08:30:00'), INTERVAL 60 MINUTE), '腰椎间盘突出症', '塞来昔布胶囊、理疗康复，避免久坐'),
(12, 112, 4, CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 19 DAY, '%Y-%m-%d'), ' 19:00:00'), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 19 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 10 MINUTE), NULL, DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 19 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 40 MINUTE), DATE_ADD(CONCAT(DATE_FORMAT(CURRENT_DATE() - INTERVAL 19 DAY, '%Y-%m-%d'), ' 19:00:00'), INTERVAL 60 MINUTE), '急性腹痛待查', '暂予解痉止痛，完善腹部超声检查');

-- ===== 评价 8 条 =====
INSERT INTO review (id, registration_id, patient_id, doctor_id, rating, content, create_time) VALUES
(1, 101, 6, 1, 5, '医生讲解清楚，对症下药，感谢！', DATE_ADD(CURRENT_DATE() - INTERVAL 30 DAY, INTERVAL 2 DAY)),
(2, 102, 7, 1, 4, '就诊流程顺畅，服务态度好。', DATE_ADD(CURRENT_DATE() - INTERVAL 29 DAY, INTERVAL 2 DAY)),
(3, 103, 8, 4, 5, '用药后症状明显缓解。', DATE_ADD(CURRENT_DATE() - INTERVAL 28 DAY, INTERVAL 2 DAY)),
(4, 104, 9, 5, 4, '候诊有序，医生很专业。', DATE_ADD(CURRENT_DATE() - INTERVAL 27 DAY, INTERVAL 2 DAY)),
(5, 105, 10, 2, 5, '复诊一次就好转了。', DATE_ADD(CURRENT_DATE() - INTERVAL 26 DAY, INTERVAL 2 DAY)),
(6, 106, 11, 4, 4, '收费透明，环境整洁。', DATE_ADD(CURRENT_DATE() - INTERVAL 25 DAY, INTERVAL 2 DAY)),
(7, 107, 12, 8, 5, '医生耐心细致，值得推荐。', DATE_ADD(CURRENT_DATE() - INTERVAL 24 DAY, INTERVAL 2 DAY)),
(8, 108, 13, 5, 4, '按医嘱休息后恢复良好。', DATE_ADD(CURRENT_DATE() - INTERVAL 23 DAY, INTERVAL 2 DAY));

-- ===== 通知 36 条（与挂号状态一致） =====
INSERT INTO notification (id, user_id, type, title, content, status, create_time) VALUES
(101, 6, 'VISIT_FINISHED', '就诊完成通知', '您 10月31日 在张伟的就诊已完成，诊断为高血压2级，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 33 DAY, INTERVAL 9 HOUR)),
(102, 7, 'VISIT_FINISHED', '就诊完成通知', '您 11月01日 在张伟的就诊已完成，诊断为高血压2级，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 32 DAY, INTERVAL 9 HOUR)),
(103, 8, 'VISIT_FINISHED', '就诊完成通知', '您 11月02日 在陈急的就诊已完成，诊断为急性腹痛待查，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 31 DAY, INTERVAL 9 HOUR)),
(104, 9, 'VISIT_FINISHED', '就诊完成通知', '您 11月03日 在刘洋的就诊已完成，诊断为月经不调，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 30 DAY, INTERVAL 9 HOUR)),
(105, 10, 'VISIT_FINISHED', '就诊完成通知', '您 11月04日 在李强的就诊已完成，诊断为腹股沟疝，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 29 DAY, INTERVAL 9 HOUR)),
(106, 11, 'VISIT_FINISHED', '就诊完成通知', '您 11月05日 在陈急的就诊已完成，诊断为急性腹痛待查，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 28 DAY, INTERVAL 9 HOUR)),
(107, 12, 'VISIT_FINISHED', '就诊完成通知', '您 11月06日 在孙立的就诊已完成，诊断为过敏性鼻炎，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 27 DAY, INTERVAL 9 HOUR)),
(108, 13, 'VISIT_FINISHED', '就诊完成通知', '您 11月07日 在刘洋的就诊已完成，诊断为月经不调，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 26 DAY, INTERVAL 9 HOUR)),
(109, 14, 'VISIT_FINISHED', '就诊完成通知', '您 11月08日 在陈急的就诊已完成，诊断为急性腹痛待查，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 25 DAY, INTERVAL 9 HOUR)),
(110, 15, 'VISIT_FINISHED', '就诊完成通知', '您 11月09日 在徐丽娜的就诊已完成，诊断为失眠（心脾两虚），处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 24 DAY, INTERVAL 9 HOUR)),
(111, 16, 'VISIT_FINISHED', '就诊完成通知', '您 11月10日 在陈静的就诊已完成，诊断为腰椎间盘突出症，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 23 DAY, INTERVAL 9 HOUR)),
(112, 17, 'VISIT_FINISHED', '就诊完成通知', '您 11月11日 在陈急的就诊已完成，诊断为急性腹痛待查，处方可在就诊记录中查看。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 22 DAY, INTERVAL 9 HOUR)),
(113, 18, 'BOOKED', '预约成功通知', '您已成功预约高峰 12月01日的门诊，单号 113，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(114, 19, 'BOOKED', '预约成功通知', '您已成功预约孙立 12月02日的门诊，单号 114，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(115, 20, 'BOOKED', '预约成功通知', '您已成功预约陈急 12月03日的门诊，单号 115，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(116, 21, 'BOOKED', '预约成功通知', '您已成功预约王芳 12月04日的门诊，单号 116，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(117, 22, 'BOOKED', '预约成功通知', '您已成功预约吴斌 12月05日的门诊，单号 117，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(118, 23, 'BOOKED', '预约成功通知', '您已成功预约陈急 12月06日的门诊，单号 118，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 3 DAY, INTERVAL 9 HOUR)),
(119, 6, 'BOOKED', '预约成功通知', '您已成功预约赵敏 12月01日的门诊，单号 119，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(120, 7, 'BOOKED', '预约成功通知', '您已成功预约徐丽娜 12月02日的门诊，单号 120，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(121, 8, 'BOOKED', '预约成功通知', '您已成功预约陈急 12月03日的门诊，单号 121，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(122, 9, 'BOOKED', '预约成功通知', '您已成功预约吴斌 12月04日的门诊，单号 122，请按时到院签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(123, 10, 'REMIND', '就诊提醒', '您预约了何刚的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(124, 11, 'REMIND', '就诊提醒', '您预约了陈急的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 3 DAY, INTERVAL 9 HOUR)),
(125, 12, 'REMIND', '就诊提醒', '您预约了郭艳的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(126, 13, 'REMIND', '就诊提醒', '您预约了张伟的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(127, 14, 'REMIND', '就诊提醒', '您预约了陈急的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(128, 15, 'REMIND', '就诊提醒', '您预约了李强的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(129, 16, 'REMIND', '就诊提醒', '您预约了李强的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(130, 17, 'REMIND', '就诊提醒', '您预约了陈急的门诊，请提前15分钟到科室分诊台签到。', 'UNREAD', DATE_ADD(CURRENT_DATE() + INTERVAL 3 DAY, INTERVAL 9 HOUR)),
(131, 18, 'CANCELLED', '预约取消通知', '您的预约（单号 131）已取消，号源已释放，已支付费用将原路退回。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 11 DAY, INTERVAL 9 HOUR)),
(132, 19, 'CANCELLED', '预约取消通知', '您的预约（单号 132）已取消，号源已释放，已支付费用将原路退回。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 10 DAY, INTERVAL 9 HOUR)),
(133, 20, 'CANCELLED', '预约取消通知', '您的预约（单号 133）已取消，号源已释放，已支付费用将原路退回。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 2 DAY, INTERVAL 9 HOUR)),
(134, 21, 'CANCELLED', '预约取消通知', '您的预约（单号 134）已取消，号源已释放，已支付费用将原路退回。', 'READ', DATE_ADD(CURRENT_DATE() - INTERVAL 1 DAY, INTERVAL 9 HOUR)),
(135, 22, 'CANCELLED', '预约取消通知', '您的预约（单号 135）已取消，号源已释放，已支付费用将原路退回。', 'READ', DATE_ADD(CURRENT_DATE(), INTERVAL 9 HOUR)),
(136, 23, 'CANCELLED', '预约取消通知', '您的预约（单号 136）已取消，号源已释放，已支付费用将原路退回。', 'READ', DATE_ADD(CURRENT_DATE() + INTERVAL 1 DAY, INTERVAL 9 HOUR));

-- ===== 收藏 20 条 =====
INSERT INTO favorite (id, patient_id, doctor_id, create_time) VALUES
(1, 6, 5, DATE_SUB(CURRENT_DATE(), INTERVAL 0 DAY)),
(2, 6, 6, DATE_SUB(CURRENT_DATE(), INTERVAL 1 DAY)),
(3, 7, 5, DATE_SUB(CURRENT_DATE(), INTERVAL 2 DAY)),
(4, 8, 7, DATE_SUB(CURRENT_DATE(), INTERVAL 3 DAY)),
(5, 9, 8, DATE_SUB(CURRENT_DATE(), INTERVAL 4 DAY)),
(6, 10, 9, DATE_SUB(CURRENT_DATE(), INTERVAL 5 DAY)),
(7, 11, 10, DATE_SUB(CURRENT_DATE(), INTERVAL 6 DAY)),
(8, 12, 11, DATE_SUB(CURRENT_DATE(), INTERVAL 7 DAY)),
(9, 13, 12, DATE_SUB(CURRENT_DATE(), INTERVAL 8 DAY)),
(10, 14, 13, DATE_SUB(CURRENT_DATE(), INTERVAL 9 DAY)),
(11, 15, 14, DATE_SUB(CURRENT_DATE(), INTERVAL 10 DAY)),
(12, 16, 5, DATE_SUB(CURRENT_DATE(), INTERVAL 11 DAY)),
(13, 17, 6, DATE_SUB(CURRENT_DATE(), INTERVAL 12 DAY)),
(14, 18, 7, DATE_SUB(CURRENT_DATE(), INTERVAL 13 DAY)),
(15, 19, 8, DATE_SUB(CURRENT_DATE(), INTERVAL 14 DAY)),
(16, 20, 9, DATE_SUB(CURRENT_DATE(), INTERVAL 15 DAY)),
(17, 21, 10, DATE_SUB(CURRENT_DATE(), INTERVAL 16 DAY)),
(18, 22, 11, DATE_SUB(CURRENT_DATE(), INTERVAL 17 DAY)),
(19, 23, 12, DATE_SUB(CURRENT_DATE(), INTERVAL 18 DAY)),
(20, 6, 13, DATE_SUB(CURRENT_DATE(), INTERVAL 19 DAY));

-- ===== 公告 6 条（均为当前季节合理内容） =====
INSERT INTO announcement (id, title, content, create_time) VALUES
(4, '冬季呼吸道疾病就诊提示', '近期呼吸道疾病患者增多，建议提前线上预约、佩戴口罩；发热患者请前往发热门诊。', DATE_SUB(NOW(), INTERVAL 2 DAY)),
(5, '新增专科门诊已开放预约', '妇科、骨科、眼科、耳鼻喉科、皮肤科、口腔科、中医科、神经内科门诊均已开放线上预约。', DATE_SUB(NOW(), INTERVAL 5 DAY)),
(6, '关于上线就诊评价功能的说明', '就诊完成后可在就诊记录中对医生进行1~5星评价，您的反馈有助于改进服务。', DATE_SUB(NOW(), INTERVAL 8 DAY)),
(7, '夜间门诊服务时间公告', '内科与急诊夜间门诊开放时间为 18:00-21:00，夜间挂号费上浮20%，请按需选择时段。', DATE_SUB(NOW(), INTERVAL 10 DAY)),
(8, '智慧医院 AI 助手上线试运行', '登录后在智能助手中可咨询挂号、费用、就诊流程等常见问题，7×24 小时为您解答。', DATE_SUB(NOW(), INTERVAL 12 DAY)),
(9, '门诊预约挂号流程优化通知', '预约成功后可在我的订单中完成支付；就诊前15分钟到科室分诊台签到，迟到可能视为过号。', DATE_SUB(NOW(), INTERVAL 15 DAY));

-- ===== 知识库 8 条 =====
INSERT INTO knowledge (id, keywords, answer, category) VALUES
(12, '医生,出诊,排班,看哪个医生', '可在医生科室页面按科室浏览医生简介与擅长领域，进入医生详情页查看未来7天可约号源并预约。', '挂号'),
(13, '评价,评分,投诉,反馈', '就诊完成后进入就诊记录可对本次就诊进行1~5星评价；如需投诉请拨打客服电话。', '就诊'),
(14, '收藏,关注医生', '在医生详情页点击收藏即可关注该医生，之后可在我的收藏中快速查看并再次预约。', '挂号'),
(15, '发票,收据,报销凭证', '挂号费发票可在就诊结束后凭就诊记录到门诊收费窗口补打；线上支付记录可在我的订单中查看。', '费用'),
(16, '签到,迟到,过号', '请按号源时段提前15分钟签到；迟到超过30分钟可能视为过号，急诊患者优先处置。', '就诊'),
(17, '儿童,小孩,儿科', '0~14岁儿童建议挂儿科门诊，由儿科医生出诊，可在线预约对应号源。', '就诊'),
(18, '妇科,骨科,眼科,牙科,皮肤科', '我院已开设妇科、骨科、眼科、耳鼻喉科、皮肤科、口腔科、中医科、神经内科等专科，可按科室预约。', '就诊'),
(19, '密码,忘记密码,登录不了', '演示账号密码均为123456（管理员为admin123）；账号被禁用请联系管理员在患者管理中恢复。', '通用');


