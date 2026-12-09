package com.example.finance_product_recommend.learning;

import jakarta.persistence.*;

// DB에 저장할 객체임을 나타내는 어노테이션 @Entity
@Entity 
// 어떤 테이블에 연결할 것인지 명시하는 어노테이션 @Table (name = "")을 통해 해당하는 테이블의 이름을 적어 명시한다.
@Table(name = "learning_notes")
public class LearningNote {
    
    // 기본키를 나타내는 어노테이션 @Id
    @Id
    // 앞서 SQL로 설정한 DB의 자동번호 생성을 사용하겠다고 IDENTITY를 나타내는 어노테이션 
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false)
    private String content;

    protected LearningNote() {
    }

    public LearningNote(String content) {
        this.content = content;
    }
    
    public Long getId() {
        return id;
    }

    public String getContent() {
        return content;
    }



}
