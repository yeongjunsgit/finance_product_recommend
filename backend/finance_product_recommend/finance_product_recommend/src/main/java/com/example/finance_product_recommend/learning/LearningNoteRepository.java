package com.example.finance_product_recommend.learning;

import org.springframework.data.jpa.repository.JpaRepository;


// JpaRepository가 interface 이기 때문에 이를 상속하려면 interface로 선언해야한다!
// JpaRepository를 상속하여 따로 메서드를 작성하지 않아도 기본적으로 제공되는 메서드를 사용할 수 있다!
public interface LearningNoteRepository 
    extends JpaRepository<LearningNote, Long> {
    
}
