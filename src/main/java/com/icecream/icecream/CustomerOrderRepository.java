package com.icecream.icecream;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

public interface CustomerOrderRepository extends JpaRepository<CustomerOrder, Integer> {
    List<CustomerOrder> findByUserUsernameOrderByIdDesc(String username);
    List<CustomerOrder> findAllByOrderByIdDesc();

    /** Cancels only if the order belongs to this user AND is still NEW. Returns 1 if cancelled, else 0. */
    @Modifying
    @Transactional
    @Query("update CustomerOrder o set o.status = 'CANCELLED' where o.id = :id and o.user.id = :userId and o.status = 'NEW'")
    int cancelIfNew(@Param("id") Integer id, @Param("userId") Integer userId);

    /** Admin status change that can never overwrite a cancelled order. */
    @Modifying
    @Transactional
    @Query("update CustomerOrder o set o.status = :status where o.id = :id and o.status <> 'CANCELLED'")
    int setStatusUnlessCancelled(@Param("id") Integer id, @Param("status") String status);
}
