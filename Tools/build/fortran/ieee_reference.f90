! Binary64 reference vectors for CPython's math.nextafter and math.ulp.
program ieee_reference
    use, intrinsic :: iso_fortran_env, only: real64, int64
    use, intrinsic :: ieee_arithmetic
    implicit none
    real(real64) :: values(16), x, y, z, inf, sub, gap
    integer :: i, j, k

    if (.not. ieee_support_datatype(0.0_real64)) stop 77
    if (radix(0.0_real64) /= 2 .or. digits(0.0_real64) /= 53 &
        .or. maxexponent(0.0_real64) /= 1024 &
        .or. storage_size(0.0_real64) /= 64) stop 77
    inf = ieee_value(0.0_real64, ieee_positive_inf)
    sub = ieee_next_after(0.0_real64, 1.0_real64)
    if (sub <= 0.0_real64 .or. sub >= tiny(sub)) stop 77
    values = [ -inf, -huge(sub), -2.0_real64, -1.0_real64, &
        -tiny(sub), -sub, -0.0_real64, 0.0_real64, sub, tiny(sub), &
        0.5_real64, 1.0_real64, 2.0_real64, huge(sub), inf, &
        ieee_value(0.0_real64, ieee_quiet_nan) ]
    do i = 1, size(values)
        x = abs(values(i))
        if (.not. ieee_is_finite(x)) then
            gap = x
        else if (x < tiny(x)) then
            gap = sub
        else
            gap = scale(1.0_real64, exponent(x) - digits(x))
        end if
        write (*, '(A,2(1X,Z16.16))') 'U', transfer(values(i), 0_int64), transfer(gap, 0_int64)
        do j = 1, size(values)
            x = values(i)
            y = values(j)
            z = x
            do k = 1, 4
                z = ieee_next_after(z, y)
                write (*, '(A,1X,I1,3(1X,Z16.16))') 'N', k, &
                    transfer(x, 0_int64), transfer(y, 0_int64), transfer(z, 0_int64)
            end do
        end do
    end do
end program ieee_reference
